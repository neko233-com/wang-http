// Independent TLS1.3 exact fixed-length streaming peer; bounded generated data, no real service.
package main

import (
	"bufio"
	"bytes"
	"crypto/tls"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"os/exec"
	"time"
)

func require(ok bool) {
	if !ok {
		panic("synthetic fixed put contract failed")
	}
}
func main() {
	require(len(os.Args) == 2)
	binary := os.Args[1]
	cert, e := tls.LoadX509KeyPair("server.pem", "server.key")
	require(e == nil)
	config := &tls.Config{Certificates: []tls.Certificate{cert}, MinVersion: tls.VersionTLS13, MaxVersion: tls.VersionTLS13, NextProtos: []string{"http/1.1"}}
	for _, mode := range []string{"success", "large", "short", "excess", "oversize_window", "abort", "deadline", "wrong_ca", "wrong_name", "scope", "bad_length", "truncate", "response_limit", "redirect", "double", "framing", "switching", "interim_only", "default_refusal"} {
		listener, e := net.Listen("tcp", "127.0.0.1:0")
		require(e == nil)
		tcp := listener.(*net.TCPListener)
		ca := "ca.der"
		if mode == "wrong_ca" {
			ca = "wrong.der"
		}
		cmd := exec.Command(binary, mode, listener.Addr().String(), ca)
		if os.Getenv("CWANG") == "0" {
			cmd.Env = []string{"CWANG=0", "PATH="}
		}
		require(cmd.Start() == nil)
		tcp.SetDeadline(time.Now().Add(2 * time.Second))
		raw, e := tcp.Accept()
		if mode == "scope" || mode == "bad_length" {
			require(e != nil)
			require(cmd.Wait() == nil)
			listener.Close()
			fmt.Println(mode, "PASS")
			continue
		}
		require(e == nil)
		raw.SetDeadline(time.Now().Add(3 * time.Second))
		secure := tls.Server(raw, config)
		e = secure.Handshake()
		if mode == "wrong_ca" || mode == "wrong_name" {
			require(e != nil)
			raw.Close()
			require(cmd.Wait() == nil)
			listener.Close()
			fmt.Println(mode, "PASS")
			continue
		}
		require(e == nil)
		state := secure.ConnectionState()
		require(state.Version == tls.VersionTLS13 && state.ServerName == "localhost" && state.NegotiatedProtocol == "http/1.1")
		req, e := http.ReadRequest(bufio.NewReader(secure))
		require(e == nil)
		require(req.Method == "PUT" && req.RequestURI == "/fixed" && req.Header.Get("Authorization") == "Bearer synthetic-fixture" && len(req.TransferEncoding) == 0)
		expected := int64(4)
		if mode == "large" {
			expected = 1048577
		}
		require(req.ContentLength == expected && req.Header.Get("Expect") == "")
		if mode != "success" {
			_, e = secure.Write([]byte("HTTP/1.1 100 Continue\r\n\r\n"))
			require(e == nil)
		}
		if mode == "large" {
			buf := make([]byte, 16384)
			var received int64
			for {
				n, err := req.Body.Read(buf)
				for _, b := range buf[:n] {
					if received == 1048576 {
						require(b == 255)
					} else {
						require(b == 173)
					}
					received++
				}
				if err == io.EOF {
					break
				}
				require(err == nil)
			}
			require(received == expected)
		} else {
			body, err := io.ReadAll(io.LimitReader(req.Body, 5))
			switch mode {
			case "short", "excess":
				require(err != nil && bytes.Equal(body, []byte{0, 255}))
			case "oversize_window", "abort", "deadline":
				require(err != nil && len(body) == 0)
			default:
				require(err == nil && bytes.Equal(body, []byte{0, 255, 128, 127}))
			}
		}
		req.Body.Close()
		if mode != "short" && mode != "excess" && mode != "oversize_window" && mode != "abort" && mode != "deadline" {
			wire := "HTTP/1.1 200 OK\r\nETag: \"fixture\"\r\nContent-Length: 2\r\n\r\n" + string([]byte{0, 255})
			if mode == "truncate" {
				wire = "HTTP/1.1 200 OK\r\nContent-Length: 4\r\n\r\n" + string([]byte{0})
			}
			if mode == "response_limit" {
				wire = "HTTP/1.1 200 OK\r\nContent-Length: 4096\r\n\r\n"
			}
			if mode == "redirect" {
				wire = "HTTP/1.1 302 Found\r\nLocation: https://other.example:9/never\r\nContent-Length: 0\r\n\r\n"
			}
			switch mode {
			case "double":
				wire = "HTTP/1.1 100 Continue\r\n\r\n" + wire
			case "framing":
				wire = "HTTP/1.1 100 Continue\r\nContent-Length: 0\r\n\r\n" + wire
			case "switching":
				wire = "HTTP/1.1 101 Switching Protocols\r\n\r\n" + wire
			case "interim_only":
				wire = ""
			}
			_, e = secure.Write([]byte(wire))
			require(e == nil)
		}
		secure.Close()
		require(cmd.Wait() == nil)
		tcp.SetDeadline(time.Now().Add(150 * time.Millisecond))
		extra, e := tcp.Accept()
		if e == nil {
			extra.Close()
			panic("unexpected retry")
		}
		listener.Close()
		fmt.Println(mode, "PASS")
	}
}
