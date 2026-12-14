package main

import (
	p6 "github.com/ezchr/go-mcjava/v776"
	p7 "github.com/ezchr/go-mcjava/v777"
	p8 "github.com/ezchr/go-mcjava/v778"
)

// Fields that change between these releases. TestCommonIDs checks the common
// registrations used directly in the exchanges against all three packages.
type layout struct {
	number                                                          int32
	release                                                         string
	compression, packs, join, position, keepalive, ping, disconnect int32
}

var releases = []layout{
	{776, "26.2", p6.ClientboundLoginLoginCompression, p6.ClientboundConfigurationSelectKnownPacks,
		p6.ClientboundPlayLogin, p6.ClientboundPlayPlayerPosition, p6.ClientboundPlayKeepAlive,
		p6.ClientboundPlayPing, p6.ClientboundPlayDisconnect},
	{777, "26.3", p7.ClientboundLoginLoginCompression, p7.ClientboundConfigurationSelectKnownPacks,
		p7.ClientboundPlayLogin, p7.ClientboundPlayPlayerPosition, p7.ClientboundPlayKeepAlive,
		p7.ClientboundPlayPing, p7.ClientboundPlayDisconnect},
	{778, "26.4", p8.ClientboundLoginSetupCompression, p8.ClientboundConfigurationSelectKnownPacks,
		p8.ClientboundPlayLogin, p8.ClientboundPlayPlayerPosition, p8.ClientboundPlayKeepAlive,
		p8.ClientboundPlayPing, p8.ClientboundPlayDisconnect},
}
