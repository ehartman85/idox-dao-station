package dao_station

import (
	"strconv"
	"strings"

	"gno.land/p/edwin/dao"
	"gno.land/p/edwin/guard"
	"gno.land/p/nt/ufmt/v0"
)

type guardedExecutor struct{}

func (guardedExecutor) Execute(p *dao.Proposal) string {
	switch p.ActionType {
	case "TREASURY_SPEND", "FUND_VAULT":
		amt, err := strconv.ParseInt(strings.TrimSpace(p.ActionPayload), 10, 64)
		if err != nil {
			panic("invalid integer spend amount in action_payload")
		}
		firewall.CheckAndRecord(amt)
		return ufmt.Sprintf("approved_spend:%d", amt)
	default:
		return "signaled"
	}
}

var (
	admin    address
	gate     *dao.AllowlistVoterGate
	firewall *guard.Firewall
	station  *dao.Station
)

func init(cur realm) {
	admin = cur.Previous().Address()
	gate = dao.NewAllowlistVoterGate()
	gate.SetMember(admin, 1)

	firewall = guard.NewFirewall(guard.Limits{
		MaxSinglePayout:  5_000_000,  // 5 GNOT
		WindowSpendLimit: 20_000_000, // 20 GNOT
		WindowBlocks:     17280,
		CooldownBlocks:   0,
	})

	station = dao.NewStation(dao.Config{
		Name:               "iDOX DAO Station",
		VotingPeriodBlocks: 100,
		TimelockBlocks:     10,
		Quorum:             1,
		PassThresholdBps:   5000,
	}, gate, guardedExecutor{})
}

func requireAdmin(cur realm) {
	if cur.Previous().Address() != admin {
		panic("unauthorized: admin only")
	}
}

func SetMember(cur realm, member address, weight uint64) {
	requireAdmin(cur)
	gate.SetMember(member, weight)
}

func SetPaused(cur realm, paused bool) {
	requireAdmin(cur)
	firewall.SetPaused(paused)
}

func UpdateGuardLimits(cur realm, maxSingle, windowLimit, windowBlocks, cooldownBlocks int64) {
	requireAdmin(cur)
	firewall.UpdateLimits(guard.Limits{
		MaxSinglePayout:  maxSingle,
		WindowSpendLimit: windowLimit,
		WindowBlocks:     windowBlocks,
		CooldownBlocks:   cooldownBlocks,
	})
}

func CreateProposal(cur realm, title, descriptionCID, actionType, actionPayload, roomRef string) uint64 {
	caller := cur.Previous().Address()
	return station.CreateProposal(caller, title, descriptionCID, actionType, actionPayload, roomRef)
}

func Vote(cur realm, propID uint64, choice uint8) {
	caller := cur.Previous().Address()
	station.Vote(caller, propID, dao.VoteChoice(choice))
}

func Finalize(cur realm, propID uint64) string {
	st := station.Finalize(propID)
	return dao.StatusLabel(st)
}

func Execute(cur realm, propID uint64) string {
	caller := cur.Previous().Address()
	return station.Execute(caller, propID)
}

func Render(path string) string {
	if path == "json/guard" {
		return firewall.RenderJSON()
	}
	if path == "" {
		return station.Render("") + "\n## Treasury Firewall\n\n```json\n" + firewall.RenderJSON() + "\n```\n"
	}
	return station.Render(path)
}
