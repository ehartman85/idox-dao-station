package dao_station

import (
	"chain"
	"strings"
	"testing"
)

func TestTwoStepRealmAdminHandoff(cur realm, t *testing.T) {
	origAdmin := admin
	origPending := pendingAdmin
	defer func() {
		admin = origAdmin
		pendingAdmin = origPending
	}()

	solo := address("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5")
	govRealmPath := "gno.land/r/gov/dao"
	govAddr := chain.PackageAddress(govRealmPath)
	guardian := address("g19ursku6szdccz6q3srf8wp870ns0vut3afpwz6")

	admin = solo
	pendingAdmin = ""

	// 1. Solo EOA proposes governance realm as next admin
	testing.SetRealm(testing.NewUserRealm(solo))
	ProposeAdmin(cross(cur), govAddr)
	if PendingAdmin() != govAddr || Admin() != solo {
		t.Fatalf("expected pending=%s admin=%s", govAddr, solo)
	}

	// 2. Old EOA cannot accept on behalf of governance realm
	mustPanic(t, "solo cannot self-accept realm transfer", func() {
		AcceptAdmin(cross(cur))
	})

	// 3. Governance realm executes cross-realm AcceptAdmin
	testing.SetRealm(testing.NewCodeRealm(govRealmPath))
	AcceptAdmin(cross(cur))
	if Admin() != govAddr || PendingAdmin() != "" {
		t.Fatalf("expected admin=%s after accept, got %s", govAddr, Admin())
	}

	// 4. Old EOA is now locked out; governance realm controls guardrails & guardian
	testing.SetRealm(testing.NewUserRealm(solo))
	mustPanic(t, "former admin locked out", func() {
		SetGuardian(cross(cur), guardian)
	})

	testing.SetRealm(testing.NewCodeRealm(govRealmPath))
	SetGuardian(cross(cur), guardian)
	if got := Render("json/admin"); !strings.Contains(got, govAddr.String()) {
		t.Fatalf("unexpected json/admin output: %s", got)
	}
}
