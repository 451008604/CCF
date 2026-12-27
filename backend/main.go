package main

import (
	"cmp"
	"context"
	"flag"
	"fmt"
	"log"
	"net"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"

	"ccf/internal/server"
	"github.com/redis/go-redis/v9"
)

func main() {
	full := flag.Bool("full", false, "启用 HTTP 静态服务和可选外部配置")
	addr := flag.String("addr", "127.0.0.1:3010", "WebSocket 监听地址")
	flag.Parse()
	var integrations server.Services
	var cert, key string
	if *full {
		cert, key = os.Getenv("TLS_CERT"), os.Getenv("TLS_KEY")
		if (cert == "") != (key == "") {
			log.Fatal("TLS_CERT 和 TLS_KEY 需要同时设置")
		}
		integrations = server.Services{AppID: os.Getenv("WX_APP_ID"), Secret: os.Getenv("WX_SECRET"), ExitURL: os.Getenv("EXIT_URL")}
		if raw := os.Getenv("REDIS_URL"); raw != "" {
			opts, err := redis.ParseURL(raw)
			if err != nil {
				log.Fatal("REDIS_URL 无效")
			}
			integrations.Redis = redis.NewClient(opts)
			defer integrations.Redis.Close()
		}
		handler, err := static(cmp.Or(os.Getenv("STATIC_DIR"), "res"))
		if err != nil {
			log.Fatal(err)
		}
		go serve(cmp.Or(os.Getenv("HTTP_ADDR"), "127.0.0.1:3011"), handler, cert, key, "http")
	} else {
		host, _, err := net.SplitHostPort(*addr)
		if err != nil || !net.ParseIP(host).IsLoopback() {
			log.Fatal("本地示例仅允许回环地址")
		}
	}
	// 使用自有监听器时，由入口接管退出信号。
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	go serve(*addr, server.New(integrations), cert, key, "ws")
	<-ctx.Done()
}

func serve(addr string, handler http.Handler, cert, key, scheme string) {
	listener, err := net.Listen("tcp", addr)
	if err != nil {
		log.Fatal(err)
	}
	srv := &http.Server{Handler: handler, ReadHeaderTimeout: 5 * time.Second, IdleTimeout: 30 * time.Second}
	if cert != "" {
		scheme += "s"
	}
	fmt.Printf("%s://%s\n", scheme, listener.Addr())
	if cert != "" {
		log.Fatal(srv.ServeTLS(listener, cert, key))
	}
	log.Fatal(srv.Serve(listener))
}

// 静态文件只允许在资源根目录内打开，不暴露目录列表。
func static(dir string) (http.Handler, error) {
	root, err := os.OpenRoot(dir)
	if err != nil {
		return nil, err
	}
	mux := http.NewServeMux()
	mux.HandleFunc("GET /", func(w http.ResponseWriter, r *http.Request) {
		name := strings.TrimPrefix(r.URL.Path, "/")
		f, err := root.Open(name)
		if err != nil {
			http.NotFound(w, r)
			return
		}
		defer f.Close()
		stat, err := f.Stat()
		if err != nil || !stat.Mode().IsRegular() {
			http.NotFound(w, r)
			return
		}
		http.ServeContent(w, r, name, stat.ModTime(), f)
	})
	return mux, nil
}
