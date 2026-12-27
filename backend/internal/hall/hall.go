// Package hall 管理房间和座位。调用方串行处理状态变更和快照入队。
package hall

import (
	"errors"
	"fmt"
	"maps"
	"slices"
	"strings"
	"time"

	"ccf/internal/game"
	"ccf/pb"
)

type Hall struct {
	rooms  map[string]*room
	byConn map[string]*room
	users  map[string]bool
}

type seat struct {
	conn    string
	profile *pb.Profile
}

type room struct {
	id        string
	seats     []*seat
	match     *game.Match
	dismissed bool
}

type Update struct {
	Room       *pb.Room
	Recipients []string
}

type Exit struct{ UserID, RoomID string }

func New() *Hall {
	return &Hall{rooms: make(map[string]*room), byConn: make(map[string]*room), users: make(map[string]bool)}
}

func (h *Hall) List() []*pb.Room {
	var waiting []*pb.Room
	for _, id := range slices.Sorted(maps.Keys(h.rooms)) {
		r := h.rooms[id]
		if r.match == nil {
			waiting = append(waiting, r.snapshot().Room)
		}
	}
	return waiting
}

func (r *room) index(conn string) int {
	return slices.IndexFunc(r.seats, func(s *seat) bool { return s != nil && s.conn == conn })
}

func (h *Hall) Join(conn string, req *pb.JoinRoom) (*Update, error) {
	id := strings.TrimSpace(req.RoomId)
	user := req.UserInfo
	uid := strings.TrimSpace(user.GetUserId())
	// 限制公开字段和座位总数，满房推送也要放进 65535 字节的帧。
	if uid == "" || len(uid) > 128 || len(id) > 128 || len(user.UserName) > 128 || len(user.HeadImg) > 512 || req.PeopleNum < 2 || req.PeopleNum > 64 {
		return nil, errors.New("玩家、房间号或房间人数无效")
	}
	if r := h.byConn[conn]; r != nil {
		if (id != "" && id != r.id) || r.seats[r.index(conn)].profile.UserId != uid {
			return nil, errors.New("请先退出当前房间")
		}
		// 重试只给本人补发，不触碰座位、分数或回合。
		u := r.snapshot()
		u.Recipients = []string{conn}
		return u, nil
	}
	if h.users[uid] {
		return nil, errors.New("该玩家已在房间中")
	}
	if id == "" {
		for n := time.Now().UnixMilli(); ; n++ {
			id = fmt.Sprint(n)
			if h.rooms[id] == nil {
				break
			}
		}
	}
	r := h.rooms[id]
	if r == nil {
		r = &room{id: id, seats: make([]*seat, req.PeopleNum)}
		h.rooms[id] = r
	}
	pos := slices.Index(r.seats, nil)
	if r.match != nil || pos < 0 {
		return nil, errors.New("房间已满或已结束")
	}
	// 仅复制公开字段，忽略客户端附加的未知字段。资料在本次入座期间只读。
	profile := &pb.Profile{UserId: uid, UserName: user.UserName, HeadImg: user.HeadImg, Score: user.Score, Gold: user.Gold}
	r.seats[pos] = &seat{conn: conn, profile: profile}
	h.byConn[conn] = r
	h.users[uid] = true
	if !slices.Contains(r.seats, nil) {
		r.match = game.Start(len(r.seats))
	}
	return r.snapshot(), nil
}

func (h *Hall) Choose(conn string, idx *uint32) (*Update, error) {
	r := h.byConn[conn]
	if r == nil {
		return nil, errors.New("房间不存在")
	}
	if r.match == nil || r.dismissed {
		return nil, errors.New("房间状态错误")
	}
	if err := r.match.Choose(r.index(conn), idx); err != nil {
		return nil, err
	}
	// 先冻结结算快照，后续离开和重试只能看到已解散状态。
	u := r.snapshot()
	r.dismissed = r.match.Finished
	return u, nil
}

func (h *Hall) Leave(conn string) (*Update, *Exit) {
	r := h.byConn[conn]
	if r == nil {
		return nil, nil
	}
	pos := r.index(conn)
	uid := r.seats[pos].profile.UserId
	r.seats[pos] = nil
	delete(h.byConn, conn)
	delete(h.users, uid)
	if !r.dismissed {
		r.match = nil
	}
	u := r.snapshot()
	if len(u.Recipients) == 0 {
		delete(h.rooms, r.id)
	}
	return u, &Exit{uid, r.id}
}

func (r *room) snapshot() *Update {
	info := &pb.Room{RoomId: r.id, PeopleNum: uint32(len(r.seats))}
	u := &Update{Room: info}
	if m := r.match; m != nil {
		info.Round = uint32(m.Round)
		if r.dismissed {
			info.RoomStatus = pb.Status_DISMISSED
		} else {
			info.RoomStatus = pb.Status_PLAYING
			if m.Finished {
				info.RoomStatus = pb.Status_ENDED
			}
			info.LastUserId = r.seats[m.Last].profile.UserId
			info.CurrentUserId = r.seats[m.Current].profile.UserId
		}
	}
	for i, s := range r.seats {
		if s == nil {
			continue
		}
		p := &pb.Player{Profile: s.profile, Pos: uint32(i), SelectIdx: -1}
		if r.match != nil {
			result := r.match.Results[i]
			p.SelectIdx, p.ChangeScore = result.Choice, result.Delta
		}
		info.Users = append(info.Users, p)
		u.Recipients = append(u.Recipients, s.conn)
	}
	return u
}
