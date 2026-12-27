package server

import (
	"encoding/binary"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"testing"
	"time"

	"ccf/pb"

	"github.com/gorilla/websocket"
	"google.golang.org/protobuf/proto"
)

var service *Server
var address string

func TestMain(m *testing.M) {
	service = New(Services{})
	srv := httptest.NewServer(service)
	address = "ws" + strings.TrimPrefix(srv.URL, "http")
	code := m.Run()
	srv.Close()
	os.Exit(code)
}

type player struct {
	t      *testing.T
	ws     *websocket.Conn
	id     string
	serial uint32
}

func connect(t *testing.T, id string) *player {
	t.Helper()
	c, _, err := websocket.DefaultDialer.DialContext(t.Context(), address, nil)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { c.Close() })
	return &player{t: t, ws: c, id: id}
}

// 独立写帧头并用官方 Protobuf 读写，避免与服务端共用封包实现掩盖错误。
func (p *player) send(id pb.Wire, msg proto.Message) {
	p.t.Helper()
	data, err := proto.Marshal(msg)
	if err != nil {
		p.t.Fatal(err)
	}
	b := binary.LittleEndian.AppendUint16(nil, uint16(id))
	b = binary.LittleEndian.AppendUint16(b, uint16(len(data)))
	if err = p.ws.WriteMessage(websocket.BinaryMessage, append(b, data...)); err != nil {
		p.t.Fatal(err)
	}
}

func (p *player) read(id pb.Wire, msg proto.Message) {
	p.t.Helper()
	p.ws.SetReadDeadline(time.Now().Add(3 * time.Second))
	typ, b, err := p.ws.ReadMessage()
	if err != nil {
		p.t.Fatal(p.id, err)
	}
	if typ != websocket.BinaryMessage || len(b) < 4 || int(binary.LittleEndian.Uint16(b[2:])) != len(b)-4 || pb.Wire(binary.LittleEndian.Uint16(b)) != id {
		p.t.Fatalf("%s 期望 %s，收到 %x", p.id, id, b)
	}
	if err = proto.Unmarshal(b[4:], msg); err != nil {
		p.t.Fatal(err)
	}
}

func (p *player) sendRequest(req *pb.Request) {
	p.serial++
	req.Serial = p.serial
	p.send(pb.Wire_REQUEST, req)
}

func (p *player) ack() *pb.Response {
	p.t.Helper()
	res := &pb.Response{}
	p.read(pb.Wire_RESPONSE, res)
	if res.Serial != p.serial {
		p.t.Fatal("应答序号错误", res)
	}
	return res
}

func (p *player) reject(req *pb.Request, want string) {
	p.t.Helper()
	p.sendRequest(req)
	failure := &pb.Failure{}
	p.read(pb.Wire_FAILURE, failure)
	if failure.Serial != p.serial || !strings.Contains(failure.Message, want) {
		p.t.Fatal(failure)
	}
}

func (p *player) update(status pb.Status) *pb.Room {
	p.t.Helper()
	u := &pb.RoomUpdate{}
	p.read(pb.Wire_ROOM_UPDATE, u)
	if u.RoomInfo == nil || u.RoomInfo.RoomStatus != status {
		p.t.Fatal(u)
	}
	return u.RoomInfo
}

func (p *player) joinReq(room string, count uint32) *pb.Request {
	return &pb.Request{Action: &pb.Request_JoinRoom{JoinRoom: &pb.JoinRoom{RoomId: room, PeopleNum: count, UserInfo: &pb.Profile{UserId: p.id, UserName: "访客"}}}}
}

func (p *player) join(room string, status pb.Status) *pb.Room {
	p.t.Helper()
	p.sendRequest(p.joinReq(room, 2))
	u := p.update(status)
	p.ack()
	return u
}

func (p *player) list() []*pb.Room {
	p.sendRequest(&pb.Request{Action: &pb.Request_RoomList{RoomList: &pb.Empty{}}})
	return p.ack().RoomList
}

func (p *player) leave() {
	p.sendRequest(&pb.Request{Action: &pb.Request_ExitRoom{ExitRoom: &pb.Empty{}}})
	p.ack()
}

func choice(idx *uint32) *pb.Request {
	return &pb.Request{Action: &pb.Request_UserSelect{UserSelect: &pb.UserSelect{Idx: idx}}}
}

func (p *player) choose(idx uint32, other *player, status pb.Status) *pb.Room {
	p.t.Helper()
	p.sendRequest(choice(&idx))
	room := p.update(status)
	p.ack()
	if !proto.Equal(room, other.update(status)) {
		p.t.Fatal("双方推送不一致")
	}
	return room
}

func TestAutoRetryAndIdentity(t *testing.T) {
	a, b, dup := connect(t, "a"), connect(t, "b"), connect(t, "a")
	a.reject(a.joinReq("", 0), "无效")
	if len(a.list()) != 0 {
		t.Fatal("非法请求建房")
	}
	r := a.join(" ", pb.Status_WAIT)
	if r.RoomId == "" || !proto.Equal(r, a.join("", pb.Status_WAIT)) || !proto.Equal(r, a.join(r.RoomId, pb.Status_WAIT)) {
		t.Fatal("重试修改了房间")
	}
	a.reject(a.joinReq("other", 2), "先退出")
	a.reject(b.joinReq(r.RoomId, 2), "先退出")
	dup.reject(dup.joinReq(r.RoomId, 2), "已在房间")
	if rooms := b.list(); len(rooms) != 1 || len(rooms[0].Users) != 1 || !proto.Equal(rooms[0], r) {
		t.Fatal(rooms)
	}
	if b.join("", pb.Status_WAIT).RoomId == r.RoomId || len(a.list()) != 2 {
		t.Fatal("自动房号冲突")
	}
	a.leave()
	b.leave()
}

func TestMatch(t *testing.T) {
	a, b, c := connect(t, "a"), connect(t, "b"), connect(t, "c")
	a.join("demo", pb.Status_WAIT)
	b.join("demo", pb.Status_PLAYING)
	a.update(pb.Status_PLAYING)
	c.reject(c.joinReq("demo", 2), "已满")
	if len(c.list()) != 0 {
		t.Fatal("满房仍在大厅")
	}
	b.reject(choice(proto.Uint32(1)), "未轮到")
	a.reject(choice(proto.Uint32(2)), "无效")
	a.reject(choice(nil), "无效")
	r := a.choose(0, b, pb.Status_PLAYING)
	if r.CurrentUserId != "b" || r.Users[0].SelectIdx != 0 || !proto.Equal(r, a.join("demo", pb.Status_PLAYING)) {
		t.Fatal(r)
	}
	r = b.choose(1, a, pb.Status_PLAYING)
	if r.Round != 1 || r.CurrentUserId != "b" || r.Users[0].SelectIdx != -1 || r.Users[0].ChangeScore == 0 || r.Users[0].ChangeScore != -r.Users[1].ChangeScore {
		t.Fatal(r)
	}
	b.choose(0, a, pb.Status_PLAYING)
	r = a.choose(1, b, pb.Status_ENDED)
	if r.Round != 1 || r.Users[0].ChangeScore != -r.Users[1].ChangeScore {
		t.Fatal(r)
	}
	a.reject(choice(proto.Uint32(1)), "状态")
	a.leave()
	b.update(pb.Status_DISMISSED)
	c.reject(c.joinReq("demo", 2), "已结束")
	b.leave()
	c.join("demo", pb.Status_WAIT)
	c.leave()
}

func TestLeaveAndReplace(t *testing.T) {
	for _, drop := range []bool{false, true} {
		t.Run(fmt.Sprint("disconnect=", drop), func(t *testing.T) {
			a, b, c := connect(t, "a"), connect(t, "b"), connect(t, "c")
			a.join("demo", pb.Status_WAIT)
			b.join("demo", pb.Status_PLAYING)
			a.update(pb.Status_PLAYING)
			a.choose(1, b, pb.Status_PLAYING)
			b.choose(0, a, pb.Status_PLAYING)
			b.choose(1, a, pb.Status_PLAYING)
			if drop {
				a.ws.Close()
			} else {
				a.leave()
			}
			r := b.update(pb.Status_WAIT)
			if r.Round != 0 || r.CurrentUserId != "" || r.LastUserId != "" || len(r.Users) != 1 || r.Users[0].ChangeScore != 0 || r.Users[0].SelectIdx != -1 || r.Users[0].Pos != 1 {
				t.Fatal(r)
			}
			r = c.join("demo", pb.Status_PLAYING)
			if r.CurrentUserId != "c" || !proto.Equal(r, b.update(pb.Status_PLAYING)) {
				t.Fatal(r)
			}
			c.choose(0, b, pb.Status_PLAYING)
			c.leave()
			b.update(pb.Status_WAIT)
			b.leave()
			if len(b.list()) != 0 {
				t.Fatal("未删除空房")
			}
		})
	}
}

func TestHeartbeatAndBinaryOnly(t *testing.T) {
	a := connect(t, "ping")
	a.send(pb.Wire_PING, &pb.Heartbeat{Nonce: 40000})
	pong := &pb.Heartbeat{}
	a.read(pb.Wire_PONG, pong)
	if pong.Nonce != 40000 {
		t.Fatal(pong)
	}
	a.reject(&pb.Request{Action: &pb.Request_Login{Login: &pb.Login{UserId: "a"}}}, "未配置")
	a.reject(&pb.Request{Action: &pb.Request_Code2Session{Code2Session: &pb.Code2Session{JsCode: "test"}}}, "未配置")
	if err := a.ws.WriteMessage(websocket.TextMessage, []byte("{}")); err != nil {
		t.Fatal(err)
	}
	a.ws.SetReadDeadline(time.Now().Add(2 * time.Second))
	if _, _, err := a.ws.ReadMessage(); !websocket.IsCloseError(err, websocket.CloseAbnormalClosure, websocket.CloseUnsupportedData) {
		t.Fatal("文本帧未断开", err)
	}
}

// 多个连接同时请求入座，所有人看到的快照必须是同一条严格递增的序列。
func TestConcurrentJoinOrder(t *testing.T) {
	const count = 12
	players := make(map[string]*player)
	for i := range count {
		id := fmt.Sprintf("p%d", i)
		players[id] = connect(t, id)
	}
	for _, p := range players {
		p.sendRequest(p.joinReq("concurrent", count))
	}
	var ordered []*pb.Room
	for id, p := range players {
		update := new(pb.RoomUpdate)
		p.read(pb.Wire_ROOM_UPDATE, update)
		r := update.RoomInfo
		n := len(r.Users)
		if n == 0 || r.Users[n-1].Profile.UserId != id {
			t.Fatal("入座顺序错误", r)
		}
		p.ack()
		snapshots := []*pb.Room{r}
		for i := n + 1; i <= count; i++ {
			status := pb.Status_WAIT
			if i == count {
				status = pb.Status_PLAYING
			}
			next := p.update(status)
			if len(next.Users) != i {
				t.Fatal("快照乱序", next)
			}
			snapshots = append(snapshots, next)
		}
		if ordered == nil {
			ordered = make([]*pb.Room, count)
		}
		for i, room := range snapshots {
			idx := n - 1 + i
			if ordered[idx] != nil && !proto.Equal(room, ordered[idx]) {
				t.Fatal("推送不一致")
			}
			ordered[idx] = room
		}
	}
	for i, user := range ordered[count-1].Users {
		p := players[user.Profile.UserId]
		// 已离开玩家不会再收到推送；其余玩家逐条收齐之前的退房通知。
		for range i {
			p.update(pb.Status_WAIT)
		}
		p.leave()
	}
}

func TestWSS(t *testing.T) {
	srv := httptest.NewTLSServer(service)
	defer srv.Close()
	dialer := websocket.Dialer{TLSClientConfig: srv.Client().Transport.(*http.Transport).TLSClientConfig}
	c, _, err := dialer.DialContext(t.Context(), "wss"+strings.TrimPrefix(srv.URL, "https"), nil)
	if err != nil {
		t.Fatal(err)
	}
	defer c.Close()
	p := &player{ws: c, t: t}
	p.send(pb.Wire_PING, &pb.Heartbeat{Nonce: 42})
	pong := new(pb.Heartbeat)
	p.read(pb.Wire_PONG, pong)
	if pong.Nonce != 42 {
		t.Fatal(pong)
	}
}
