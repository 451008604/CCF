package server

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"io"
	"log"
	"net/http"
	"net/url"
	"strings"
	"time"

	"ccf/internal/hall"
	"ccf/pb"

	"github.com/redis/go-redis/v9"
	"google.golang.org/protobuf/encoding/protojson"
)

type Services struct {
	AppID, Secret, ExitURL string
	Redis                  *redis.Client
}

var client = &http.Client{Timeout: 5 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}

func (s Services) exchange(ctx context.Context, code string) (string, error) {
	if s.AppID == "" || s.Secret == "" {
		return "", errors.New("未配置微信服务")
	}
	if strings.TrimSpace(code) == "" {
		return "", errors.New("登录码为空")
	}
	q := url.Values{"appid": {s.AppID}, "secret": {s.Secret}, "js_code": {code}, "grant_type": {"authorization_code"}}
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, "https://api.weixin.qq.com/sns/jscode2session?"+q.Encode(), nil)
	if err != nil {
		return "", errors.New("微信请求无效")
	}
	res, err := client.Do(req)
	// 请求 URL 含密钥，禁止向用户或日志透传底层报错。
	if err != nil {
		return "", errors.New("微信服务不可用")
	}
	defer res.Body.Close()
	var data struct {
		OpenID  string
		ErrCode int
	}
	if res.StatusCode != http.StatusOK || json.NewDecoder(io.LimitReader(res.Body, 65536)).Decode(&data) != nil || data.ErrCode != 0 || data.OpenID == "" {
		return "", errors.New("微信换取用户标识失败")
	}
	return data.OpenID, nil
}

func (s Services) profile(ctx context.Context, id string) (*pb.Profile, error) {
	if s.Redis == nil {
		return nil, errors.New("未配置 Redis")
	}
	if strings.TrimSpace(id) == "" {
		return nil, errors.New("玩家标识为空")
	}
	data, err := s.Redis.Get(ctx, id).Bytes()
	if errors.Is(err, redis.Nil) {
		return &pb.Profile{}, nil
	}
	if err != nil {
		return nil, errors.New("读取玩家信息失败")
	}
	user := &pb.Profile{}
	// 兼容已有的 camelCase JSON，丢弃会话及非公开字段。
	if (protojson.UnmarshalOptions{DiscardUnknown: true}).Unmarshal(data, user) != nil {
		return nil, errors.New("玩家信息格式错误")
	}
	return user, nil
}

func (s Services) notify(exit hall.Exit) {
	data, _ := json.Marshal(map[string]string{"user_id": exit.UserID, "code": exit.RoomID})
	res, err := client.Post(s.ExitURL, "application/json", bytes.NewReader(data))
	if err == nil {
		defer res.Body.Close()
		if res.StatusCode/100 == 2 {
			return
		}
	}
	log.Print("退房通知失败")
}
