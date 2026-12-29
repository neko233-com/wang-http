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
	if err != nil || request.Method != "POST" || request.URL.Path != "/binary" || request.Header.Get("Authorization") != "Bearer synthetic-fixture" || request.ContentLength != 4 || !bytes.Equal(body, []byte{0, 255, 128, 127}) {
		return fmt.Errorf("incorrect bounded request")
	}
	payload := []byte{0, 255, 128, 195}
	write := func(data []byte) error { _, err := socket.Write(data); return err }
	switch mode {
	case "fixed", "repeat":
		if err := write(append([]byte("HTTP/1.1 200 OK\r\nContent-Length: 4\r\n\r\n"), payload...)); err != nil {
			return err
		}
		if mode == "fixed" {
			time.Sleep(550 * time.Millisecond)
		}
	case "chunked":
		if err := write(append([]byte("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n4\r\n"), payload[:2]...)); err != nil {
			return err
		}
		time.Sleep(10 * time.Millisecond)
		if err := write(append(payload[2:], []byte("\r\n0\r\nX-Trace: yes\r\n\r\n")...)); err != nil {
			return err
		}
		time.Sleep(550 * time.Millisecond)
	case "close":
		if err := write(append([]byte("HTTP/1.1 200 OK\r\n\r\n"), payload...)); err != nil {
			return err
		}
	case "clean_truncated":
		if err := write(append([]byte("HTTP/1.1 200 OK\r\nContent-Length: 9\r\n\r\n"), payload...)); err != nil {
			return err
		}
	case "truncated":
		// Unterminated TLS transport: no authenticated close_notify. Do not
		// permit otherwise valid close-delimited bytes to count as success.
		if err := write(append([]byte("HTTP/1.1 200 OK\r\n\r\n"), payload...)); err != nil {
			return err
		}
		return raw.Close()
	case "oversize":
		if err := write([]byte("HTTP/1.1 200 OK\r\nContent-Length: 9999\r\n\r\n")); err != nil {
			return err
		}
	case "stall":
		time.Sleep(350 * time.Millisecond)
	case "redirect":
		if err := write([]byte("HTTP/1.1 302 Found\r\nLocation: https://wrong.example.test/\r\nContent-Length: 0\r\n\r\n")); err != nil {
			return err
		}
	default:
		return fmt.Errorf("unexpected mode")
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
	for _, mode := range []string{"fixed", "chunked", "close", "wrong_ca", "wrong_name", "handshake_stall", "truncated", "clean_truncated", "oversize", "stall", "redirect", "repeat"} {
		if err := run(os.Args[1], mode, config); err != nil {
			panic(err)
		}
	}
	fmt.Println("HTTPS gate: 12 modes, 20 same-process repeated sessions, no automatic replay")
}
