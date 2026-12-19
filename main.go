package main

import (
	"bytes"
	"context"
	"crypto/rand"
	"encoding/base64"
	"fmt"
	"io"
	"os"
	"time"

	"github.com/google/go-tdx-guest/abi"
	"github.com/google/go-tdx-guest/client"
	pb "github.com/google/go-tdx-guest/proto/tdx"
	"github.com/google/go-tdx-guest/verify"
)

func collect(nonce [64]byte) ([]byte, error) {
	p, err := client.GetQuoteProvider()
	if err != nil {
		return nil, err
	}
	if err := p.IsSupported(); err != nil {
		return nil, err
	}
	return client.GetRawQuote(p, nonce)
}

func policy() *verify.Options {
	opts := verify.DefaultOptions()
	opts.GetCollateral = true
	opts.CheckRevocations = true
	opts.DisableTcbStatusCheck = false
	return opts
}

func verifyQuote(ctx context.Context, raw []byte, nonce [64]byte) error {
	q, err := abi.QuoteToProto(raw)
	if err != nil {
		return err
	}
	v4, ok := q.(*pb.QuoteV4)
	if !ok {
		return fmt.Errorf("unsupported quote version")
	}
	if err := checkBody(v4.GetTdQuoteBody(), nonce); err != nil {
		return err
	}
	return verify.TdxQuoteContext(ctx, v4, policy())
}

func checkBody(b *pb.TDQuoteBody, nonce [64]byte) error {
	if !bytes.Equal(b.GetReportData(), nonce[:]) {
		return fmt.Errorf("wrong challenge")
	}
	if a := b.GetTdAttributes(); len(a) != 8 || a[0]&1 != 0 {
		return fmt.Errorf("invalid attributes or debug TD")
	}
	return nil
}

type collector func([64]byte) ([]byte, error)
type verifier func(context.Context, []byte, [64]byte) error

func run(ctx context.Context, out io.Writer, show bool, get collector, check verifier) int {
	var nonce [64]byte
	if _, err := rand.Read(nonce[:]); err != nil {
		fmt.Fprintln(out, "unavailable")
		return 2
	}
	raw, err := get(nonce)
	if err != nil || len(raw) == 0 {
		fmt.Fprintln(out, "unavailable")
		return 2
	}
	if err := check(ctx, raw, nonce); err != nil || ctx.Err() != nil {
		fmt.Fprintln(out, "verification failed")
		return 1
	}
	fmt.Fprintln(out, "TDX quote locally verified")
	if show {
		fmt.Fprintln(out, base64.StdEncoding.EncodeToString(raw))
	}
	return 0
}

func main() {
	show := len(os.Args) == 2 && os.Args[1] == "--show-quote"
	if len(os.Args) > 1 && !show {
		fmt.Fprintln(os.Stderr, "usage: rex-tdx-check [--show-quote]")
		os.Exit(2)
	}
	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	code := run(ctx, os.Stdout, show, collect, verifyQuote)
	cancel()
	os.Exit(code)
}
