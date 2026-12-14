package main

import (
	"net"
	"testing"
	"time"

	p6 "github.com/ezchr/go-mcjava/v776"
	p7 "github.com/ezchr/go-mcjava/v777"
	p8 "github.com/ezchr/go-mcjava/v778"
	"github.com/ezchr/go-mcjava/wire"
)

func TestCommonIDs(t *testing.T) {
	groups := [][3]int32{
		{p6.ServerboundStatusStatusRequest, p7.ServerboundStatusStatusRequest, p8.ServerboundStatusStatusRequest},
		{p6.ClientboundStatusStatusResponse, p7.ClientboundStatusStatusResponse, p8.ClientboundStatusStatusResponse},
		{p6.ServerboundStatusPingRequest, p7.ServerboundStatusPingRequest, p8.ServerboundStatusPingRequest},
		{p6.ClientboundStatusPongResponse, p7.ClientboundStatusPongResponse, p8.ClientboundStatusPongResponse},
		{p6.ServerboundLoginHello, p7.ServerboundLoginHello, p8.ServerboundLoginHello},
		{p6.ClientboundLoginLoginFinished, p7.ClientboundLoginLoginFinished, p8.ClientboundLoginLoginFinished},
		{p6.ServerboundLoginLoginAcknowledged, p7.ServerboundLoginLoginAcknowledged, p8.ServerboundLoginLoginAcknowledged},
		{p6.ServerboundConfigurationClientInformation, p7.ServerboundConfigurationClientInformation, p8.ServerboundConfigurationClientInformation},
		{p6.ServerboundConfigurationSelectKnownPacks, p7.ServerboundConfigurationSelectKnownPacks, p8.ServerboundConfigurationSelectKnownPacks},
		{p6.ClientboundConfigurationKeepAlive, p7.ClientboundConfigurationKeepAlive, p8.ClientboundConfigurationKeepAlive},
		{p6.ServerboundConfigurationKeepAlive, p7.ServerboundConfigurationKeepAlive, p8.ServerboundConfigurationKeepAlive},
		{p6.ClientboundConfigurationRegistryData, p7.ClientboundConfigurationRegistryData, p8.ClientboundConfigurationRegistryData},
		{p6.ClientboundConfigurationFinishConfiguration, p7.ClientboundConfigurationFinishConfiguration, p8.ClientboundConfigurationFinishConfiguration},
		{p6.ServerboundConfigurationFinishConfiguration, p7.ServerboundConfigurationFinishConfiguration, p8.ServerboundConfigurationFinishConfiguration},
		{p6.ServerboundPlayAcceptTeleportation, p7.ServerboundPlayAcceptTeleportation, p8.ServerboundPlayAcceptTeleportation},
		{p6.ServerboundPlayPlayerLoaded, p7.ServerboundPlayPlayerLoaded, p8.ServerboundPlayPlayerLoaded},
		{p6.ServerboundPlayPong, p7.ServerboundPlayPong, p8.ServerboundPlayPong},
		{p6.ServerboundPlayKeepAlive, p7.ServerboundPlayKeepAlive, p8.ServerboundPlayKeepAlive},
		{p6.ServerboundHandshakeIntention, p7.ServerboundHandshakeIntention, p8.ServerboundHandshakeIntention},
	}
	for _, row := range groups {
		if row[0] != row[1] || row[1] != row[2] {
			t.Fatalf("registration differs: %v", row)
		}
	}
	for i, v := range releases {
		if v.number != int32(776+i) || v.join != int32(0x31+i) || v.position != int32(0x48+i) || v.keepalive != int32(0x2c+i) {
			t.Fatalf("wrong protocol-specific registration for %s", v.release)
		}
	}
}

func TestPoseFields(t *testing.T) {
	var w wire.Writer
	w.VarInt(teleport)
	if !acceptsPosition(776, wire.NewReader(w.B)) || acceptsPosition(777, wire.NewReader(w.B)) {
		t.Fatal("teleport ID alone has the wrong scope")
	}
	for _, value := range position {
		w.Float64(value)
	}
	for _, value := range rotation {
		w.Float32(value)
	}
	if acceptsPosition(776, wire.NewReader(w.B)) {
		t.Fatal("extra coordinates accepted")
	}
	for _, version := range []int32{777, 778} {
		if !acceptsPosition(version, wire.NewReader(w.B)) {
			t.Fatal("complete pose rejected")
		}
		for i := 0; i < len(w.B); i++ {
			changed := append([]byte(nil), w.B...)
			changed[i] ^= 1
			if acceptsPosition(version, wire.NewReader(changed)) {
				t.Fatal("changed pose accepted")
			}
		}
	}
}

func TestStrictPacketRead(t *testing.T) {
	for _, tt := range []struct {
		id   int32
		body []byte
		ok   bool
	}{
		{1, []byte{0, 0, 0, 7}, true}, {2, []byte{0, 0, 0, 7}, false},
		{1, []byte{0, 0, 0}, false}, {1, []byte{0, 0, 0, 7, 9}, false},
	} {
		client, sock := net.Pipe()
		client.SetDeadline(time.Now().Add(time.Second))
		sock.SetDeadline(time.Now().Add(time.Second))
		peer := exchange{conn: wire.NewConn(sock), result: &sample{}}
		finished := make(chan error, 1)
		go func() { finished <- wire.NewConn(client).Send(tt.id, tt.body) }()
		err := peer.receive("sample", 1, func(r *wire.Reader) bool { return r.Int32() == 7 })
		client.Close()
		sock.Close()
		if writeErr := <-finished; writeErr != nil {
			t.Fatal(writeErr)
		}
		if (err == nil) != tt.ok {
			t.Fatalf("unexpected packet verdict %v", err)
		}
	}
}

func TestStatusAndEndpointChecks(t *testing.T) {
	test := sample{Mode: "status", Client: []byte(`{"ok":true,"kind":"status","mapped":true,"version":"26.4","protocol":778,"capacity":17,"players":2,"ping_us":12}`)}
	if err := test.validate(releases[2]); err != nil {
		t.Fatal(err)
	}
	if test.validate(releases[1]) == nil {
		t.Fatal("accepted the wrong status release")
	}
	test.Mode = "keepalive"
	if test.validate(releases[2]) == nil {
		t.Fatal("status accepted as a join")
	}
	for _, host := range []string{"", "localhost", "::", "0.0.0.0"} {
		test.Host = host
		if err := inspect("", releases[0], &test); err == nil || err.Error() != "unexpected host" || test.Port != 0 {
			t.Fatal("unexpected host reached socket setup")
		}
	}
}
