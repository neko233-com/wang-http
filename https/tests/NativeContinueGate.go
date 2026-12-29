// Isolated independent Go TLS1.3 peer and Wang subprocess fixture.
// Uses only disposable fixture certs and synthetic Authorization bytes.
package main

import (
	"bufio"
	"bytes"
	"context"
	"crypto/tls"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"os/exec"
	"time"
)

func peer(raw *net.TCPConn, config *tls.Config, mode string) error {
	defer raw.Close()
	_ = raw.SetDeadline(time.Now().Add(3 * time.Second))
	if mode == "handshake_stall" {
		time.Sleep(350 * time.Millisecond)
		return nil
	}
	socket := tls.Server(raw, config)
	if err := socket.Handshake(); err != nil {
		if mode == "wrong_ca" || mode == "wrong_name" {
			return nil
		}
		return fmt.Errorf("handshake: %w", err)
	}
	if mode == "wrong_ca" || mode == "wrong_name" {
		return fmt.Errorf("unexpected verified handshake for negative trust test")
	}
	if socket.ConnectionState().NegotiatedProtocol != "http/1.1" {
		return fmt.Errorf("ALPN mismatch")
	}
	request, err := http.ReadRequest(bufio.NewReader(socket))
	if err != nil {
		return err
	}
	body, err := io.ReadAll(io.LimitReader(request.Body, 5))
	_ = request.Body.Close()
	if err != nil || request.Method != "PUT" || request.URL.Path != "/binary" || request.Header.Get("Expect") != "" || request.Header.Get("Authorization") != "Bearer synthetic-fixture" || request.ContentLength != 4 || !bytes.Equal(body, []byte{0, 255, 128, 127}) {
		return fmt.Errorf("incorrect bounded request")
	}
	final := "HTTP/1.1 201 Created\r\nLocation: hdfs://rpc:8020/file\r\nContent-Length: 0\r\n\r\n"
	interim := "HTTP/1.1 100 Continue\r\nDate: synthetic\r\n\r\n"
	reply := ""
	switch mode {
	case "valid":
		reply = interim + final
	case "final_only":
		reply = final
	case "early_reject":
		reply = "HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\n\r\n"
	case "double":
		reply = interim + interim + final
	case "framing":
		reply = "HTTP/1.1 100 Continue\r\nContent-Length: 0\r\n\r\n" + final
	case "malformed":
		reply = "HTTP/1.1 100 Continue\r\nmalformed\r\n\r\n" + final
	case "switching":
		reply = "HTTP/1.1 101 Switching Protocols\r\n\r\n" + final
	case "truncate":
		reply = interim
	case "duplicate_location":
		reply = interim + "HTTP/1.1 201 Created\r\nLocation: hdfs://rpc:8020/file\r\nlocation: hdfs://rpc:8020/other\r\nContent-Length: 0\r\n\r\n"
	case "default_refusal":
		reply = interim + final
	default:
		return fmt.Errorf("unexpected mode")
	}
	if mode == "valid" {
		for _, part := range []string{reply[:7], reply[7:23], reply[23:45], reply[45:]} {
			if _, err := socket.Write([]byte(part)); err != nil {
				return err
			}
			time.Sleep(time.Millisecond)
		}
	} else if _, err := socket.Write([]byte(reply)); err != nil {
		return err
	}
	// For completed frames the client may already have closed, so the peer's
	// best-effort reciprocal close alert need not be accepted by the socket.
	_ = socket.Close()
	return nil
}
func run(bin, mode string, config *tls.Config) error {
	listener, err := net.ListenTCP("tcp4", &net.TCPAddr{IP: net.IPv4(127, 0, 0, 1)})
	if err != nil {
		return err
	}
	defer listener.Close()
	_ = listener.SetDeadline(time.Now().Add(5 * time.Second))
	n := 1
	if mode == "repeat" {
		n = 20
	}
	done := make(chan error, 1)
	go func() {
		for i := 0; i < n; i++ {
			c, e := listener.AcceptTCP()
			if e != nil {
				done <- e
				return
			}
			if e = peer(c, config, mode); e != nil {
				done <- e
				return
			}
		}
		_ = listener.SetDeadline(time.Now().Add(80 * time.Millisecond))
		c, e := listener.AcceptTCP()
		if e == nil {
			c.Close()
			done <- fmt.Errorf("unexpected replay connection")
			return
		}
		if timeout, ok := e.(net.Error); !ok || !timeout.Timeout() {
			done <- e
			return
		}
		done <- nil
	}()
	ca := "ca.der"
	if mode == "wrong_ca" {
		ca = "wrong.der"
	}
	ctx, cancel := context.WithTimeout(context.Background(), 6*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, bin, mode, listener.Addr().String(), ca)
	if os.Getenv("CWANG") == "0" {
		cmd.Env = []string{"CWANG=0", "PATH="}
	}
	output, err := cmd.CombinedOutput()
	if err != nil {
		listener.Close()
		return fmt.Errorf("%s child: %w\n%s", mode, err, output)
	}
	if err = <-done; err != nil {
		return fmt.Errorf("%s peer: %w", mode, err)
	}
	fmt.Print(string(output))
	return nil
}
func main() {
	if len(os.Args) != 2 {
		panic("expected exact Wang executable")
	}
	cert, err := tls.LoadX509KeyPair("server.pem", "server.key")
	if err != nil {
		panic(err)
	}
	config := &tls.Config{Certificates: []tls.Certificate{cert}, MinVersion: tls.VersionTLS13, MaxVersion: tls.VersionTLS13, NextProtos: []string{"http/1.1"}}
	for _, mode := range []string{"valid", "final_only", "early_reject", "double", "framing", "malformed", "switching", "truncate", "duplicate_location", "default_refusal", "wrong_ca", "wrong_name"} {
		if err := run(os.Args[1], mode, config); err != nil {
			panic(err)
		}
	}
	fmt.Println("HTTPS PUT Continue: 12 modes, no automatic replay")
}
