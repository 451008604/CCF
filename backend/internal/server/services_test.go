package server

import (
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"ccf/internal/hall"
	"github.com/alicebob/miniredis/v2"
	"github.com/redis/go-redis/v9"
)

func TestRedisProfile(t *testing.T) {
	db := miniredis.RunT(t)
	s := Services{Redis: redis.NewClient(&redis.Options{Addr: db.Addr()})}
	defer s.Redis.Close()
	if err := db.Set("a", `{"userId":"a","userName":"测试","score":-10,"gold":12,"token":"ignored","pos":3}`); err != nil {
		t.Fatal(err)
	}
	p, err := s.profile(t.Context(), "a")
	if err != nil || p.UserId != "a" || p.UserName != "测试" || p.Score != -10 || p.Gold != 12 || strings.Contains(p.String(), "ignored") {
		t.Fatal(p, err)
	}
	if p, err = s.profile(t.Context(), "missing"); err != nil || p.UserId != "" {
		t.Fatal(p, err)
	}
}

type mockTransport func(*http.Request) (*http.Response, error)

func (f mockTransport) RoundTrip(r *http.Request) (*http.Response, error) { return f(r) }

func TestWeChat(t *testing.T) {
	// 只在本地拦截请求，验证参数转义和返回值筛选。
	orig := client
	t.Cleanup(func() { client = orig })
	s := Services{AppID: "app", Secret: "test"}
	for _, ok := range []bool{true, false} {
		client = &http.Client{Transport: mockTransport(func(r *http.Request) (*http.Response, error) {
			q := r.URL.Query()
			if q.Get("js_code") != "a&b" || q.Get("appid") != "app" || q.Get("secret") != "test" || q.Get("grant_type") != "authorization_code" {
				t.Fatal("换取标识的参数错误")
			}
			body := `{"openid":"user","session_key":"ignored"}`
			if !ok {
				body = `{"errcode":40029}`
			}
			return &http.Response{StatusCode: 200, Body: io.NopCloser(strings.NewReader(body))}, nil
		})}
		id, err := s.exchange(t.Context(), "a&b")
		if ok && (err != nil || id != "user") || !ok && (err == nil || id != "") {
			t.Fatal(id, err)
		}
	}
}

func TestExitCallback(t *testing.T) {
	received := make(chan map[string]string, 1)
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var args map[string]string
		if r.Method != "POST" || json.NewDecoder(r.Body).Decode(&args) != nil {
			t.Error("无效通知")
		}
		received <- args
	}))
	defer srv.Close()
	Services{ExitURL: srv.URL}.notify(hall.Exit{UserID: "a", RoomID: "demo"})
	select {
	case args := <-received:
		if args["user_id"] != "a" || args["code"] != "demo" {
			t.Fatal(args)
		}
	default:
		t.Fatal("未收到退房通知")
	}
}
