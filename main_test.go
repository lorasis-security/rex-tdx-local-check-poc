package main

import (
	"bytes"
	"context"
	"errors"
	"strings"
	"testing"
	"time"

	"github.com/google/go-tdx-guest/abi"
	pb "github.com/google/go-tdx-guest/proto/tdx"
	fixtures "github.com/google/go-tdx-guest/testing"
	"github.com/google/go-tdx-guest/testing/testdata"
	"github.com/google/go-tdx-guest/verify"
)

func TestSimulatedRun(t *testing.T) {
	for _, tc := range []struct {
		name string
		code int
		want string
	}{
		{"accepted", 0, "TDX quote locally verified\nZml4dHVyZQ==\n"},
		{"redacted", 0, "TDX quote locally verified\n"},
		{"no device", 2, "unavailable\n"},
		{"empty", 2, "unavailable\n"},
		{"denied", 1, "verification failed\n"},
		{"timeout", 1, "verification failed\n"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var issued [64]byte
			ctx, cancel := context.WithCancel(context.Background())
			defer cancel()
			get := func(n [64]byte) ([]byte, error) {
				issued = n
				switch tc.name {
				case "no device":
					return nil, errors.New("missing")
				case "empty":
					return nil, nil
				}
				return []byte("fixture"), nil
			}
			checked := false
			check := func(_ context.Context, raw []byte, n [64]byte) error {
				checked = true
				if n != issued || string(raw) != "fixture" || n == [64]byte{} {
					t.Fatal("challenge or evidence lost")
				}
				if tc.name == "denied" {
					return errors.New("rejected")
				}
				if tc.name == "timeout" {
					cancel()
				}
				return nil
			}
			var out bytes.Buffer
			got := run(ctx, &out, tc.name != "redacted", get, check)
			if got != tc.code || out.String() != tc.want || checked != (tc.code != 2) {
				t.Fatalf("unexpected disposition: code=%d checked=%v", got, checked)
			}
		})
	}
}

func TestSimulatedBody(t *testing.T) {
	var n [64]byte
	n[0] = 21
	b := &pb.TDQuoteBody{ReportData: n[:], TdAttributes: make([]byte, 8)}
	if err := checkBody(b, n); err != nil {
		t.Fatal(err)
	}
	if err := checkBody(b, [64]byte{}); err == nil {
		t.Fatal("accepted replay against new challenge")
	}
	b.TdAttributes[0] = 1
	if err := checkBody(b, n); err == nil {
		t.Fatal("accepted debug TD")
	}
}

func TestMalformedQuote(t *testing.T) {
	if err := verifyQuote(context.Background(), []byte("SIMULATED"), [64]byte{}); err == nil {
		t.Fatal("accepted malformed quote")
	}
}

func TestRecordedQuoteCannotAnswerNewChallenge(t *testing.T) {
	var n [64]byte
	n[0] = 212
	if err := verifyQuote(context.Background(), testdata.RawQuote, n); err == nil || err.Error() != "wrong challenge" {
		t.Fatalf("unexpected replay result: %v", err)
	}
}

type unavailablePCS struct{}

func (unavailablePCS) Get(string) (map[string][]string, []byte, error) {
	return nil, nil, errors.New("SIMULATED collateral unavailable")
}

func TestOfflineIntelPolicy(t *testing.T) {
	q, err := abi.QuoteToProto(testdata.RawQuote)
	if err != nil {
		t.Fatal(err)
	}
	for _, tc := range []struct {
		name, reason string
		year         int
	}{
		{"unacceptable TCB", "no matching TCB level", 2023},
		{"expired collateral", "expired", 2053},
		{"no collateral", "SIMULATED collateral unavailable", 2023},
	} {
		t.Run(tc.name, func(t *testing.T) {
			o := policy()
			if !o.CheckRevocations || !o.GetCollateral || o.DisableTcbStatusCheck || o.TrustedRoots != nil {
				t.Fatal("weakened verifier policy")
			}
			o.Getter = fixtures.TestGetter
			if tc.name == "no collateral" {
				o.Getter = unavailablePCS{}
			}
			when := time.Date(tc.year, 7, 1, 1, 0, 0, 0, time.UTC)
			o.Now = &verify.TimeSet{PckCertChain: when, TcbInfo: when, QeIdentity: when, PckCrl: when, RootCaCrl: when}
			if err := verify.TdxQuoteContext(context.Background(), q, o); err == nil || !strings.Contains(err.Error(), tc.reason) {
				t.Fatalf("unexpected policy result: %v", err)
			}
		})
	}
}
