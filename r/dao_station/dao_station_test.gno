package dao_station

import (
	"strings"
	"testing"

	"gno.land/p/edwin/dao"
)

func TestDAOStationGuardedExecution(cur realm, t *testing.T) {
	alice := address("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5")
	bob := address("g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne")

	// Reset admin & fast windows for unit test
	admin = alice
	station.Config.VotingPeriodBlocks = 0
	station.Config.TimelockBlocks = 0

	testing.SetRealm(testing.NewUserRealm(alice))
	SetMember(cross(cur), alice, 2)
	SetMember(cross(cur), bob, 1)

	propID := CreateProposal(cross(cur), "Fund Phase 1 Audit", "QmAuditSpec", "FUND_VAULT", "2500000", "prop-audit-1")
	Vote(cross(cur), propID, uint8(dao.VoteYes))

	testing.SetRealm(testing.NewUserRealm(bob))
	Vote(cross(cur), propID, uint8(dao.VoteNo))

	status := Finalize(cross(cur), propID)
	if status != "PASSED" {
		t.Fatalf("expected PASSED, got %s", status)
	}

	res := Execute(cross(cur), propID)
	if res != "approved_spend:2500000" {
		t.Fatalf("unexpected execute result: %s", res)
	}

	guardJSON := Render("json/guard")
	if !strings.Contains(guardJSON, `"total_spent":2500000`) {
		t.Fatalf("expected total_spent 2500000 in guard json, got %s", guardJSON)
	}
}
