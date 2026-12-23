package guard

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
)

func mustPanic(t *testing.T, label string, fn func()) {
	t.Helper()
	panicked := false
	func() {
		defer func() {
			if r := recover(); r != nil {
				panicked = true
			}
		}()
		fn()
	}()
	if !panicked {
		t.Fatalf("expected panic for %s", label)
	}
}

func TestFirewallGuardrailsAndAutoExpiringPause(t *testing.T) {
	guardian := testutils.TestAddress("guardian")
	stranger := testutils.TestAddress("stranger")

	fw := NewFirewall(Limits{
		MaxSinglePayout:  1000,
		WindowSpendLimit: 1500,
		WindowBlocks:     100,
		CooldownBlocks:   0,
	})

	fw.CheckAndRecord(1000)
	if fw.TotalSpent != 1000 || fw.PayoutCount != 1 {
		t.Fatalf("unexpected totals: spent=%d count=%d", fw.TotalSpent, fw.PayoutCount)
	}

	mustPanic(t, "single payout cap", func() { fw.CheckAndRecord(1001) })
	mustPanic(t, "window spend cap", func() { fw.CheckAndRecord(600) })

	fw.CheckAndRecord(500)
	if fw.WindowSpent != 1500 {
		t.Fatalf("expected window spent 1500, got %d", fw.WindowSpent)
	}

	// Guardian setup and bounded pause checks
	fw.SetGuardian(guardian)
	mustPanic(t, "unauthorized pause", func() { fw.TriggerEmergencyPause(stranger, 50) })
	mustPanic(t, "exceed max pause blocks", func() { fw.TriggerEmergencyPause(guardian, MaxPauseBlocks+1) })

	fw.TriggerEmergencyPause(guardian, 50)
	if !fw.IsPaused() {
		t.Fatal("expected firewall to be paused after guardian trigger")
	}
	mustPanic(t, "paused circuit breaker", func() { fw.CheckAndRecord(1) })

	if out := fw.RenderJSON(); !strings.Contains(out, `"paused":true`) || !strings.Contains(out, `"total_spent":1500`) {
		t.Fatalf("unexpected guard json: %s", out)
	}

	// Auto-expiry after 50 blocks without admin intervention
	testing.SkipHeights(50)
	if fw.IsPaused() {
		t.Fatal("expected emergency pause to auto-expire after durationBlocks")
	}
}
