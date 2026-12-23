package idox_treasury

import (
	"chain"
	"testing"
)

func TestTreasuryTwoStepRealmAdminHandoff(cur realm, t *testing.T) {
	origAdmin := admin
	origPending := pendingAdmin
	defer func() {
		admin = origAdmin
		pendingAdmin = origPending
	}()

	solo := address("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5")
	govRealmPath := "gno.land/r/gov/dao"
	govAddr := chain.PackageAddress(govRealmPath)

	admin = solo
	pendingAdmin = ""

	// 1. Solo EOA proposes governance realm
	testing.SetRealm(testing.NewUserRealm(solo))
	ProposeAdmin(cross(cur), govAddr)
	if PendingAdmin() != govAddr || Admin() != solo {
		t.Fatalf("expected pending=%s admin=%s", govAddr, solo)
	}

	// 2. Old EOA cannot self-accept
	if revive(func() { AcceptAdmin(cross(cur)) }) == nil {
		t.Fatal("expected panic when old admin attempts AcceptAdmin")
	}

	// 3. Governance realm accepts via cross-realm call
	testing.SetRealm(testing.NewCodeRealm(govRealmPath))
	AcceptAdmin(cross(cur))
	if Admin() != govAddr || PendingAdmin() != "" {
		t.Fatalf("expected admin=%s after accept, got %s", govAddr, Admin())
	}

	// 4. Former admin is locked out; governance realm can update settings
	testing.SetRealm(testing.NewUserRealm(solo))
	if revive(func() { SetMinSweep(cross(cur), 2_000_000) }) == nil {
		t.Fatal("expected panic for former admin after transfer")
	}

	testing.SetRealm(testing.NewCodeRealm(govRealmPath))
	SetMinSweep(cross(cur), 2_000_000)
	if minSweepUgnot != 2_000_000 {
		t.Fatalf("expected minSweepUgnot=2000000, got %d", minSweepUgnot)
	}
}
