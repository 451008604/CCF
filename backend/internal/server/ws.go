package server

import (
	"context"
	"errors"
	"net/http"
	"sync"

	"ccf/internal/hall"
	"ccf/pb"

	"github.com/451008604/nets"
	"github.com/gorilla/websocket"
	"google.golang.org/protobuf/proto"
)

type Server struct {
	mu       sync.Mutex
	hall     *hall.Hall
	peers    map[string]*peer
	services Services
}

type packet struct {
	id   pb.Wire
	body proto.Message
}
type peer struct {
	nets.IConnection
	out chan packet
}

// nets 的配置、连接管理器和路由表是进程级单例，启动时只注册一次。
func New(services Services) *Server {
	s := &Server{hall: hall.New(), peers: make(map[string]*peer), services: services}
	conf := nets.GetServerConf()
	conf.ProtocolIsJson = false
	conf.ConnRWTimeOut = 15
	conf.MaxPackSize = 65535
	nets.SetCustomServer(&nets.CustomServer{AppConf: conf})
	manager := nets.GetInstanceConnManager()
	manager.SetConnOpened(s.open)
	manager.SetConnClosed(s.close)
	router := nets.GetInstanceMsgHandler()
	router.AddRouter(int32(pb.Wire_REQUEST), func() proto.Message { return &pb.Request{} }, func(c nets.IConnection, m proto.Message) {
		s.request(c, m.(*pb.Request))
	})
	router.AddRouter(int32(pb.Wire_PING), func() proto.Message { return &pb.Heartbeat{} }, func(c nets.IConnection, m proto.Message) {
		c.SendMsg(int32(pb.Wire_PONG), m)
	})
	return s
}

// 自管监听地址以支持临时端口和 TLS。升级后的读写、拆包和路由交给 nets。
func (s *Server) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	up := websocket.Upgrader{}
	ws, err := up.Upgrade(w, r, nil)
	if err != nil {
		return
	}
	ws.SetReadLimit(4 + 65535)
	conn := nets.NewConnectionWS(nets.GetServerWS(), ws)
	nets.GetInstanceConnManager().Add(conn)
}

func (s *Server) open(c nets.IConnection) {
	p := &peer{IConnection: c, out: make(chan packet, 64)}
	s.mu.Lock()
	s.peers[c.GetConnId()] = p
	s.mu.Unlock()
	go func() {
		for {
			select {
			case <-c.ConnCtx().Done():
				return
			case msg := <-p.out:
				c.SendMsg(int32(msg.id), msg.body)
			}
		}
	}()
}

// SendMsg 在网络拥塞时可能阻塞。每人按序发送，慢连接掉线后统一清座。
func (p *peer) enqueue(id pb.Wire, body proto.Message) {
	select {
	case p.out <- packet{id, body}:
	default:
		p.Close()
	}
}

func (s *Server) close(c nets.IConnection) {
	c.Close()
	s.mu.Lock()
	defer s.mu.Unlock()
	delete(s.peers, c.GetConnId())
	s.leave(c.GetConnId())
}

func (s *Server) leave(conn string) {
	update, exit := s.hall.Leave(conn)
	if exit != nil {
		s.publish(update)
		if s.services.ExitURL != "" {
			go s.services.notify(*exit)
		}
	}
}

func (s *Server) publish(update *hall.Update) {
	if update == nil {
		return
	}
	msg := &pb.RoomUpdate{RoomInfo: update.Room}
	for _, id := range update.Recipients {
		if p := s.peers[id]; p != nil {
			p.enqueue(pb.Wire_ROOM_UPDATE, msg)
		}
	}
}

func (s *Server) request(c nets.IConnection, req *pb.Request) {
	resp := &pb.Response{Serial: req.Serial}
	// 外部 I/O 不占用房间锁。同连接请求由 nets 固定到同一 worker。
	err := s.account(c.ConnCtx(), req, resp)
	s.mu.Lock()
	defer s.mu.Unlock()
	id := c.GetConnId()
	p := s.peers[id]
	if p == nil || c.IsClose() {
		return
	}

	// 状态变更、生成不可变快照、广播入队和应答保持同一顺序。
	var update *hall.Update
	switch op := req.Action.(type) {
	case *pb.Request_RoomList:
		resp.RoomList = s.hall.List()
	case *pb.Request_JoinRoom:
		update, err = s.hall.Join(id, op.JoinRoom)
	case *pb.Request_UserSelect:
		update, err = s.hall.Choose(id, op.UserSelect.Idx)
	case *pb.Request_ExitRoom:
		s.leave(id)
	case *pb.Request_Code2Session, *pb.Request_Login:
	default:
		err = errors.New("未知请求")
	}
	if err == nil && proto.Size(resp) > 65535 {
		err = errors.New("查询结果超过单包上限")
	}
	if err != nil {
		p.enqueue(pb.Wire_FAILURE, &pb.Failure{Serial: req.Serial, Message: err.Error()})
		return
	}
	s.publish(update)
	p.enqueue(pb.Wire_RESPONSE, resp)
}

func (s *Server) account(ctx context.Context, req *pb.Request, resp *pb.Response) error {
	var err error
	switch op := req.Action.(type) {
	case *pb.Request_Code2Session:
		resp.Openid, err = s.services.exchange(ctx, op.Code2Session.JsCode)
	case *pb.Request_Login:
		resp.UserInfo, err = s.services.profile(ctx, op.Login.UserId)
	}
	return err
}
