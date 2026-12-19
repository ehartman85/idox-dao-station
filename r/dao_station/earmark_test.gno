package dao_station

import (
	"strings"
	"testing"
)

func TestDAOMultisigAndSoulboundEarmark(cur realm, t *testing.T) {
	founder := address("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5")
	signer2 := address("g19ursku6szdccz6q3srf8wp870ns0vut3afpwz6")
	outsider := address("g1sn5uk23fqjr9u28y4g8lp53taxfugg80vplfp0")
	msRealm := address("g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne")

	initLaunchRegistry(signer2, outsider, founder, true, 100)

	testing.SetOriginCaller(founder)
	LaunchDAO(
		cross(cur),
		"solar-coop",
		"Solar Co-op DAO",
		"Community microgrid grants",
		"QmSolar",
		msRealm,
		"dao_boards:room/solar-public",
		"idox_rooms:room/solar-private",
	)

	// Bind 2-of-2 multisig & earmark Soulbound badge types
	BindDAOMultisigAndBadges(
		cross(cur),
		"solar-coop",
		msRealm,
		1,
		2,
		founder.String()+","+signer2.String(),
	)

	if !HasDAOBadge("solar-coop", founder) || !HasDAOBadge("solar-coop", signer2) {
		t.Fatal("expected founder and signer2 to have active DAO earmark badges")
	}
	if HasDAOBadge("solar-coop", outsider) {
		t.Fatal("expected outsider not to hold DAO earmark badge")
	}

	// Verify portal JSON includes multisig + badge + dual-room refs
	out := RenderDAOJSON("solar-coop")
	if !strings.Contains(out, `"signer_badge":"DAO_SIGNER:solar-coop"`) || !strings.Contains(out, `"multisig_id":1`) {
		t.Fatalf("unexpected RenderDAOJSON output: %s", out)
	}

	// Revoking signer2 immediately strips their badge earmark
	RevokeEarmarkedSigner(cross(cur), "solar-coop", signer2, "Rotated off council")
	if HasDAOBadge("solar-coop", signer2) {
		t.Fatal("expected signer2 badge to be inactive immediately after revocation")
	}
}
