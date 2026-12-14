package main

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"reflect"
	"runtime"
	"strconv"
	"time"
)

const upstream = "github.com/ezchr/go-mcjava v0.2.9"

type sample struct {
	Host     string          `json:"host"`
	Port     int             `json:"port"`
	Protocol int32           `json:"protocol"`
	Mode     string          `json:"mode"`
	OK       bool            `json:"ok"`
	Error    string          `json:"error,omitempty"`
	Events   []string        `json:"events"`
	Sent     int             `json:"sent"`
	Received int             `json:"received"`
	Decoded  int             `json:"decodedBytes"`
	Ping     string          `json:"statusNonce,omitempty"`
	Echo     string          `json:"playNonce,omitempty"`
	Client   json.RawMessage `json:"client,omitempty"`
}

type report struct {
	Library      string   `json:"library"`
	Go           string   `json:"go"`
	ClientSHA256 string   `json:"clientSHA256"`
	Tests        []sample `json:"tests"`
	Passed       int      `json:"passed"`
}

func (s *sample) validate(version layout) error {
	var doc map[string]any
	if err := json.Unmarshal(s.Client, &doc); err != nil {
		return err
	}
	expected := map[string]any{"ok": true, "protocol": float64(version.number)}
	timing := "session_us"
	if s.Mode == "status" {
		timing = "ping_us"
		expected["kind"] = "status"
		expected["version"] = version.release
		expected["players"] = float64(2)
		expected["capacity"] = float64(17)
		expected["mapped"] = true
	} else {
		expected["kind"] = "join"
		expected["joined"] = true
		expected["disconnected"] = s.Mode == "disconnect"
		expected["entity"] = float64(entity)
		expected["dimension"] = float64(0)
		expected["game_mode"] = float64(1)
		expected["hardcore"] = false
		expected["view_distance"] = float64(8)
		expected["simulation_distance"] = float64(5)
		expected["compression"] = float64(threshold)
		expected["decoded_bytes"] = float64(s.Decoded)
		expected["frames_in"] = float64(s.Sent)
		expected["frames_out"] = float64(s.Received)
		for _, name := range []string{"teleports", "keepalives", "configurations", "joins"} {
			expected[name] = float64(1)
		}
		expected["position"] = []any{position[0], position[1], position[2]}
		expected["rotation"] = []any{float64(rotation[0]), float64(rotation[1])}
	}
	if us, ok := doc[timing].(float64); !ok || us <= 0 {
		return fmt.Errorf("invalid %s", timing)
	}
	for name, want := range expected {
		if !reflect.DeepEqual(doc[name], want) {
			return fmt.Errorf("incorrect client field %s", name)
		}
	}
	return nil
}

func checkedEndpoint(sock *net.TCPConn, test *sample) error {
	local := sock.LocalAddr().(*net.TCPAddr)
	peer := sock.RemoteAddr().(*net.TCPAddr)
	if local.IP.String() != test.Host || local.Port != test.Port || peer.IP.String() != test.Host {
		return fmt.Errorf("unexpected endpoint")
	}
	return nil
}

func inspect(binary string, v layout, test *sample) error {
	var family string
	switch test.Host {
	case "::1":
		family = "tcp6"
	case "127.0.0.1":
		family = "tcp4"
	default:
		return fmt.Errorf("unexpected host")
	}
	address := &net.TCPAddr{IP: net.ParseIP(test.Host), Port: 0}
	listener, err := net.ListenTCP(family, address)
	if err != nil {
		return err
	}
	defer listener.Close()
	actual := listener.Addr().(*net.TCPAddr)
	if actual.IP.String() != test.Host || actual.Port <= 0 {
		return fmt.Errorf("unexpected listener")
	}
	test.Port = actual.Port
	until := time.Now().Add(4 * time.Second)
	if err := listener.SetDeadline(until); err != nil {
		return err
	}
	ctx, cancel := context.WithDeadline(context.Background(), until)
	defer cancel()
	op := "join"
	if test.Mode == "status" {
		op = "status"
	}
	args := []string{op, actual.String(), "--protocol", strconv.Itoa(int(v.number)), "--timeout-ms", "2600", "--json"}
	if op == "join" {
		args = append(args, "--name", name, "--until", test.Mode)
	}
	cmd := exec.CommandContext(ctx, binary, args...)
	cmd.Env = []string{"LC_ALL=C"}
	var stdout, stderr bytes.Buffer
	cmd.Stdout = &stdout
	cmd.Stderr = &stderr
	if err := cmd.Start(); err != nil {
		return err
	}
	sock, exchangeErr := listener.AcceptTCP()
	if exchangeErr == nil {
		if exchangeErr = checkedEndpoint(sock, test); exchangeErr == nil {
			if exchangeErr = sock.SetDeadline(until); exchangeErr == nil {
				exchangeErr = serve(sock, v, test)
			}
		}
		sock.Close()
	}
	if exchangeErr != nil {
		cancel()
	}
	exit := cmd.Wait()
	if exchangeErr != nil {
		return exchangeErr
	}
	if exit != nil {
		return exit
	}
	if stderr.Len() != 0 {
		return fmt.Errorf("unexpected stderr")
	}
	if !json.Valid(stdout.Bytes()) {
		return fmt.Errorf("invalid CLI JSON")
	}
	test.Client = stdout.Bytes()
	return test.validate(v)
}

func checksum(file string) (string, error) {
	f, err := os.Open(file)
	if err != nil {
		return "", err
	}
	defer f.Close()
	hash := sha256.New()
	if _, err = io.Copy(hash, f); err != nil {
		return "", err
	}
	return fmt.Sprintf("%x", hash.Sum(nil)), nil
}

func run() error {
	client := flag.String("client", "", "trusted local executable")
	wanted := flag.String("sha256", "", "expected lowercase SHA-256")
	path := flag.String("report", "", "new private JSON file")
	flag.Parse()
	if flag.NArg() != 0 || *client == "" || *path == "" || len(*wanted) != 64 {
		return fmt.Errorf("usage: secondary --client PATH --sha256 SHA256 --report NEW.json")
	}
	binary, err := filepath.Abs(*client)
	if err != nil {
		return err
	}
	if digest, err := checksum(binary); err != nil || digest != *wanted {
		return fmt.Errorf("client digest mismatch")
	}
	if _, err := os.Lstat(*path); !os.IsNotExist(err) {
		return fmt.Errorf("expected a new report path")
	}
	result := report{Library: upstream, Go: runtime.Version(), ClientSHA256: *wanted}
	for _, host := range []string{"::1", "127.0.0.1"} {
		for _, v := range releases {
			for _, mode := range []string{"status", "keepalive", "disconnect"} {
				t := sample{Host: host, Protocol: v.number, Mode: mode}
				if err := inspect(binary, v, &t); err != nil {
					t.Error = err.Error()
					fmt.Fprintln(os.Stderr, host, v.number, mode, err)
				} else {
					t.OK = true
					result.Passed++
				}
				result.Tests = append(result.Tests, t)
			}
		}
	}
	if digest, err := checksum(binary); err != nil || digest != *wanted {
		return fmt.Errorf("client changed during run")
	}
	output, err := os.OpenFile(*path, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0600)
	if err != nil {
		return err
	}
	writer := json.NewEncoder(output)
	writer.SetIndent("", "  ")
	err = writer.Encode(result)
	closeErr := output.Close()
	if err != nil {
		return err
	}
	if closeErr != nil {
		return closeErr
	}
	fmt.Printf("%d/%d local exchanges passed\n", result.Passed, len(result.Tests))
	if result.Passed != len(result.Tests) {
		return fmt.Errorf("failed exchanges recorded")
	}
	return nil
}

func main() {
	if err := run(); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
