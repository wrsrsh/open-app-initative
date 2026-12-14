package main

import (
	"crypto/rand"
	"encoding/binary"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"strconv"

	id "github.com/ezchr/go-mcjava/v778"
	"github.com/ezchr/go-mcjava/wire"
)

const (
	name      = "LabVisitor"
	dimension = "interop:chamber"
	entity    = 261
	threshold = 8
	teleport  = 300001
	options   = 2
)

var position = [3]float64{-33.125, 67.25, 51.875}
var rotation = [2]float32{121.5, -18.25}

// A test instance has a new codec and exactly one socket. The protocol
// library owns packet lengths, compression and primitive encoding.
type exchange struct {
	layout
	conn   *wire.Conn
	result *sample
}

func (e *exchange) send(label string, packet int32, w *wire.Writer) error {
	if err := e.conn.Send(packet, w.B); err != nil {
		return fmt.Errorf("%s: %w", label, err)
	}
	e.result.Events = append(e.result.Events, fmt.Sprintf(">%s 0x%02x", label, packet))
	e.result.Sent++
	e.result.Decoded += wire.VarIntSize(packet) + len(w.B)
	return nil
}

func (e *exchange) receive(label string, expected int32, check func(*wire.Reader) bool) error {
	packet, body, err := e.conn.ReadPacket()
	if err != nil {
		return fmt.Errorf("%s: %w", label, err)
	}
	if packet != expected {
		return fmt.Errorf("%s: received ID %#x, expected %#x", label, packet, expected)
	}
	r := wire.NewReader(body)
	if (check != nil && !check(r)) || r.Err != nil || r.Len() != 0 {
		return fmt.Errorf("%s: invalid payload (%d bytes)", label, len(body))
	}
	e.result.Events = append(e.result.Events, fmt.Sprintf("<%s 0x%02x", label, packet))
	e.result.Received++
	return nil
}

func (e *exchange) status() error {
	if err := e.receive("status.request", id.ServerboundStatusStatusRequest, nil); err != nil {
		return err
	}
	description, err := json.Marshal(map[string]any{
		"version":     map[string]any{"name": e.release, "protocol": e.number},
		"players":     map[string]any{"online": 2, "max": 17},
		"description": map[string]string{"text": "Local wire check"},
	})
	if err != nil {
		return err
	}
	var w wire.Writer
	w.String(string(description))
	if err := e.send("status.response", id.ClientboundStatusStatusResponse, &w); err != nil {
		return err
	}
	var nonce int64
	if err := e.receive("status.ping", id.ServerboundStatusPingRequest, func(r *wire.Reader) bool {
		nonce = r.Int64()
		return true
	}); err != nil {
		return err
	}
	w.Reset()
	w.Int64(nonce)
	e.result.Ping = strconv.FormatInt(nonce, 10)
	return e.send("status.pong", id.ClientboundStatusPongResponse, &w)
}

func (e *exchange) login() error {
	var visitor [16]byte
	if err := e.receive("login.hello", id.ServerboundLoginHello, func(r *wire.Reader) bool {
		label := r.String(16)
		visitor = r.UUID()
		return label == name && visitor != [16]byte{}
	}); err != nil {
		return err
	}
	var w wire.Writer
	w.VarInt(threshold)
	if err := e.send("login.compression", e.compression, &w); err != nil {
		return err
	}
	delayed := e.number == 778 && e.result.Mode == "keepalive"
	if e.number == 778 && !delayed {
		// Apply options while still in Login. The empty acknowledgement
		// arrives with the old framing.
		w.Reset()
		w.Byte(options)
		if err := e.send("login.apply_options", id.ClientboundLoginApplyOptions, &w); err != nil {
			return err
		}
		if err := e.receive("login.options_applied", id.ServerboundLoginOptionsApplied, nil); err != nil {
			return err
		}
	}
	if !delayed {
		e.conn.SetThreshold(threshold)
	}
	w.Reset()
	w.UUID(visitor)
	w.String(name)
	w.VarInt(0) // profile properties
	w.UUID([16]byte{0x56, 0x21, 0x85, 0x31, 0xc5, 0x0e, 0x45, 0x75, 0x84, 0x05, 0xaa, 0x02, 0x52, 0x34, 0x67, 0x09})
	if e.number == 778 {
		w.Byte(options)
	}
	if err := e.send("login.finished", id.ClientboundLoginLoginFinished, &w); err != nil {
		return err
	}
	if err := e.receive("login.ack", id.ServerboundLoginLoginAcknowledged, nil); err != nil {
		return err
	}
	if delayed {
		e.conn.SetThreshold(threshold)
	}
	return nil
}

func readSettings(r *wire.Reader) bool {
	language, distance := r.String(16), r.Int8()
	chat, colors := r.VarInt(), r.Byte()
	r.Byte() // skin bits
	hand, filter, listed, particles := r.VarInt(), r.Byte(), r.Byte(), r.VarInt()
	return language == "en_us" && distance > 0 && chat >= 0 && chat <= 2 &&
		colors <= 1 && hand >= 0 && hand <= 1 && filter <= 1 && listed <= 1 && particles >= 0 && particles <= 2
}

func (e *exchange) configuration() error {
	if err := e.receive("config.settings", id.ServerboundConfigurationClientInformation, readSettings); err != nil {
		return err
	}
	var w wire.Writer
	w.VarInt(1)
	w.String("interop")
	w.String("paper")
	w.String("1")
	if err := e.send("config.packs", e.packs, &w); err != nil {
		return err
	}
	if err := e.receive("config.reply", id.ServerboundConfigurationSelectKnownPacks, func(r *wire.Reader) bool {
		return r.VarInt() == 0
	}); err != nil {
		return err
	}
	const check int64 = -0x4000000000000001
	w.Reset()
	w.Int64(check)
	if err := e.send("config.keepalive", id.ClientboundConfigurationKeepAlive, &w); err != nil {
		return err
	}
	if err := e.receive("config.echo", id.ServerboundConfigurationKeepAlive, func(r *wire.Reader) bool {
		return r.Int64() == check
	}); err != nil {
		return err
	}
	w.Reset()
	w.String("interop:sample")
	w.VarInt(1)
	w.String("interop:empty")
	w.Bool(true)
	w.Raw([]byte{10, 0}) // anonymous empty NBT compound
	if err := e.send("config.registry", id.ClientboundConfigurationRegistryData, &w); err != nil {
		return err
	}
	if err := e.send("config.finish", id.ClientboundConfigurationFinishConfiguration, &wire.Writer{}); err != nil {
		return err
	}
	return e.receive("config.done", id.ServerboundConfigurationFinishConfiguration, nil)
}

func (e *exchange) entry() error {
	var w wire.Writer
	w.Int32(entity)
	w.Bool(false) // hardcore
	w.VarInt(1)
	w.String(dimension)
	w.VarInt(17)
	w.VarInt(8)
	w.VarInt(5)
	w.Bool(false) // reduced debug info
	w.Bool(true)  // respawn screen
	w.Bool(false) // limited crafting
	w.VarInt(0)   // dimension type
	w.String(dimension)
	if e.number == 778 {
		w.VarInt(1)
		w.VarInt(0) // absent previous mode
	} else {
		w.Int64(11)
		w.Byte(1)
		w.Int8(-1)
		w.Bool(false) // debug
	}
	w.Bool(true)  // flat
	w.Bool(false) // no death location
	w.VarInt(0)
	w.VarInt(63)
	w.Bool(false) // offline
	w.Bool(false) // no secure chat
	return e.send("play.join", e.join, &w)
}

func acceptsPosition(number int32, r *wire.Reader) bool {
	if r.VarInt() != teleport {
		return false
	}
	if number >= 777 {
		for _, v := range position {
			if r.Float64() != v {
				return false
			}
		}
		for _, v := range rotation {
			if r.Float32() != v {
				return false
			}
		}
	}
	return r.Err == nil && r.Len() == 0
}

func (e *exchange) controls() error {
	var w wire.Writer
	w.VarInt(teleport)
	for _, v := range position {
		w.Float64(v)
	}
	for i := 0; i < 3; i++ {
		w.Float64(0)
	}
	for _, v := range rotation {
		w.Float32(v)
	}
	w.Int32(0) // absolute coordinates
	if err := e.send("play.position", e.position, &w); err != nil {
		return err
	}
	if err := e.receive("play.confirm", id.ServerboundPlayAcceptTeleportation, func(r *wire.Reader) bool {
		return acceptsPosition(e.number, r)
	}); err != nil {
		return err
	}
	if err := e.receive("play.loaded", id.ServerboundPlayPlayerLoaded, nil); err != nil {
		return err
	}
	w.Reset()
	w.Int32(-4317)
	if err := e.send("play.ping", e.ping, &w); err != nil {
		return err
	}
	if err := e.receive("play.pong", id.ServerboundPlayPong, func(r *wire.Reader) bool {
		return r.Int32() == -4317
	}); err != nil {
		return err
	}
	var b [4]byte
	if _, err := rand.Read(b[:]); err != nil {
		return err
	}
	// Both signs, with an odd low bit well beyond floating-point precision.
	nonce := int64(1)<<60 | int64(binary.BigEndian.Uint32(b[:])) | 1
	if e.result.Mode == "disconnect" {
		nonce = -nonce
	}
	w.Reset()
	w.Int64(nonce)
	if err := e.send("play.keepalive", e.keepalive, &w); err != nil {
		return err
	}
	if err := e.receive("play.echo", id.ServerboundPlayKeepAlive, func(r *wire.Reader) bool {
		return r.Int64() == nonce
	}); err != nil {
		return err
	}
	e.result.Echo = strconv.FormatInt(nonce, 10)
	if e.result.Mode == "disconnect" {
		const reason = "Lab complete"
		w.Reset()
		w.Byte(8) // anonymous NBT string
		w.Uint16(uint16(len(reason)))
		w.Raw([]byte(reason))
		return e.send("play.disconnect", e.disconnect, &w)
	}
	return nil
}

func serve(sock net.Conn, version layout, result *sample) error {
	c := wire.NewConn(sock)
	c.SetMaxPacket(4096)
	e := exchange{version, c, result}
	state := int32(2)
	if result.Mode == "status" {
		state = 1
	}
	if err := e.receive("handshake", id.ServerboundHandshakeIntention, func(r *wire.Reader) bool {
		return r.VarInt() == version.number && r.String(255) == result.Host &&
			int(r.Uint16()) == result.Port && r.VarInt() == state
	}); err != nil {
		return err
	}
	if state == 1 {
		if err := e.status(); err != nil {
			return err
		}
	} else {
		for _, step := range []func() error{e.login, e.configuration, e.entry, e.controls} {
			if err := step(); err != nil {
				return err
			}
		}
	}
	if _, _, err := c.ReadPacket(); err != io.EOF {
		return fmt.Errorf("expected clean close, received %v", err)
	}
	return nil
}
