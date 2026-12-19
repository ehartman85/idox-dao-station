package dao_station

import (
	"testing"
)

func TestDAOLaunchPoolApprovalAndClawback(cur realm, t *testing.T) {
	founder := address("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5")
	idoxGov := address("g19ursku6szdccz6q3srf8wp870ns0vut3afpwz6")
	gnoGov := address("g1sn5uk23fqjr9u28y4g8lp53taxfugg80vplfp0")
	stationGov := address("g1us8428u2a5satrlxzagqqa5m6vmuze025anjlj")
	treasury := address("g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne")

	initLaunchRegistry(idoxGov, gnoGov, stationGov, true, 100)

	// 1. Launching without a public board must panic
	testing.SetOriginCaller(founder)
	if revive(func() {
		LaunchDAO(cross(cur), "no-board-dao", "No Board DAO", "tag", "QmMan", treasury, "", "")
	}) == nil {
		t.Fatal("expected panic when launching DAO without a public board")
	}

	// 2. Valid named DAO launch with mandatory public board
	daoID := LaunchDAO(
		cross(cur),
		"builders-guild",
		"Builders Guild DAO",
		"Open milestone grants",
		"QmManifesto1",
		treasury,
		"gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/dao_boards:room/1",
		"",
	)
	if daoID == 0 {
		t.Fatal("expected non-zero DAO ID")
	}

	// 3. Cross-governance mismatch: IDOX gov cannot approve a Gno.land community pool
	testing.SetOriginCaller(idoxGov)
	if revive(func() {
		AttachApprovedFundingSource(
			cross(cur),
			"builders-guild",
			SourceGnolandCommunityPool,
			gnoGov,
			"gno-pool-1",
			"dao_boards:room/2",
			10_000_000,
			"govdao-prop-42",
		)
	}) == nil {
		t.Fatal("expected panic when IDOX gov tries to approve a Gno.land community pool")
	}

	// 4. Atone TBD source must be rejected until wired
	if revive(func() {
		AttachApprovedFundingSource(
			cross(cur),
			"builders-guild",
			SourceAtoneTBD,
			idoxGov,
			"atone-pool-1",
			"dao_boards:room/3",
			5_000_000,
			"atone-prop-1",
		)
	}) == nil {
		t.Fatal("expected panic for unenabled SourceAtoneTBD")
	}

	// 5. Gno.land gov approves a Gno.land community pool (with mandatory pool board)
	testing.SetOriginCaller(gnoGov)
	gnoSrcID := AttachApprovedFundingSource(
		cross(cur),
		"builders-guild",
		SourceGnolandCommunityPool,
		gnoGov,
		"gno-pool-1",
		"dao_boards:room/2",
		10_000_000,
		"govdao-prop-42",
	)

	// 6. Record accountable spend with reason; exceeding allocation must panic
	seq := RecordDAOSpend(
		cross(cur),
		"builders-guild",
		gnoSrcID,
		founder,
		4_000_000,
		"TREASURY_SPEND",
		"Milestone 1 testnet deliverable",
		"QmProof1",
	)
	if seq != 1 {
		t.Fatalf("expected ledger seq 1, got %d", seq)
	}
	if revive(func() {
		RecordDAOSpend(cross(cur), "builders-guild", gnoSrcID, founder, 7_000_000, "TREASURY_SPEND", "Overspend", "QmProof2")
	}) == nil {
		t.Fatal("expected panic when spend exceeds approved pool allocation")
	}

	// 7. IDOX gov cannot claw back a Gno.land-funded pool
	testing.SetOriginCaller(idoxGov)
	if revive(func() {
		ClawbackMaliciousDAO(cross(cur), "builders-guild", gnoSrcID, 6_000_000, "Wrong authority", "QmEv")
	}) == nil {
		t.Fatal("expected panic when IDOX gov attempts clawback on Gno.land pool")
	}

	// 8. Gno.land gov claws back malicious DAO & freezes future spends
	testing.SetOriginCaller(gnoGov)
	cbSeq := ClawbackMaliciousDAO(
		cross(cur),
		"builders-guild",
		gnoSrcID,
		6_000_000,
		"Malicious diversion detected",
		"QmAuditReport",
	)
	if cbSeq != 2 {
		t.Fatalf("expected clawback ledger seq 2, got %d", cbSeq)
	}

	spec := getDAOBySlug("builders-guild")
	if !spec.ClawedBack || !spec.Gov.EmergencyPaused {
		t.Fatal("expected DAO to be marked clawed back and emergency paused")
	}
	if revive(func() {
		RecordDAOSpend(cross(cur), "builders-guild", gnoSrcID, founder, 1_000, "TREASURY_SPEND", "Post-clawback attempt", "QmX")
	}) == nil {
		t.Fatal("expected panic when spending from a clawed-back DAO")
	}
}
