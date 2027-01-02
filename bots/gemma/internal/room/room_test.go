package room

import (
	"reflect"
	"strings"
	"testing"
	"unicode/utf8"
)

const (
	alice = `{"id":"aa01","name":"alice","nick":"alice","identity":"none"}`
	bob   = `{"id":"bb02","name":"bob","nick":"bob","identity":"age","signed":"verified","fingerprint":"fde3 3b8a 9eb2 6180"}`
)

func TestReader(t *testing.T) {
	a := Peer{ID: "aa01", Name: "alice", Nick: "alice"}
	b := Peer{ID: "bb02", Name: "bob", Nick: "bob", Key: "fde33b8a9eb26180", Proven: true}
	r := &Reader{}
	for _, c := range []struct {
		line string
		want []Event
	}{
		{`{"t":"hello","v":1,"version":"0.6.1"}`, []Event{{Kind: Other, Text: "chat 0.6.1"}}},
		{`{"t":"hello","v":2,"version":"1.0.0"}`, []Event{{Kind: Failure, Text: "chat 1.0.0 speaks version 2 of its JSON interface, not 1"}}},
		{`{"t":"identity","fingerprint":"fde3 3b8a","secret":"AGE-SECRET-KEY"}`, []Event{{Kind: Identity, Text: "signing as fde3 3b8a"}}},
		{`{"t":"ready","room":"x","password":"hunter2","me":{"id":"cc03"}}`, []Event{{Kind: Banner, Text: "in the room"}}},
		{`{"t":"peers","list":[` + alice + `]}`, []Event{{Kind: Join, ID: "aa01", Sender: "alice", Nick: "alice", Online: 2}, {Kind: Peers, Peers: []Peer{a}}}},
		{`{"t":"line","kind":"message","from":"aa01","nick":"alice","text":"hi","mention":true}`, []Event{{Kind: Message, ID: "aa01", Sender: "alice", Nick: "alice", Text: "hi", Mention: true}}},
		{`{"t":"line","kind":"message","from":"aa01","nick":"alice","text":"psst","direct":true}`, []Event{{Kind: Direct, ID: "aa01", Sender: "alice", Nick: "alice", Text: "psst"}}},
		{`{"t":"line","kind":"message","from":"cc03","nick":"Gemma","text":"my own","mine":true}`, nil},
		{`{"t":"line","kind":"note","text":"* a note"}`, []Event{{Kind: Console, Text: "* a note"}}},
		{`{"t":"peers","list":[` + bob + `]}`, []Event{{Kind: Leave, ID: "aa01", Sender: "alice", Nick: "alice", Online: 1}, {Kind: Join, ID: "bb02", Sender: "bob", Nick: "bob", Online: 2}, {Kind: Peers, Peers: []Peer{b}}}},
		{`{"t":"error","text":"no"}`, []Event{{Kind: Failure, Text: "no"}}},
		{`{"t":"files","list":[{"num":1}]}`, nil},
		{`{"t":"peers","list":7}`, []Event{{Kind: Other, Text: `couldn't read a "peers" line`}}},
		{`not json`, []Event{{Kind: Other, Text: "a line that isn't a JSON object"}}},
	} {
		if got := r.Parse([]byte(c.line)); !reflect.DeepEqual(got, c.want) {
			t.Errorf("Parse(%s) = %+v, want %+v", c.line, got, c.want)
		}
	}
}

func TestCleanNeverStartsACommand(t *testing.T) {
	for _, in := range []string{
		":quit",
		"  :quit",
		": : :send /etc/passwd",
		"‎:quit",
		"⁦​ :quit",
		"\n\t:quit",
		"\x1b[31m:quit",
		" 　:quit",
	} {
		out := Clean(in, MaxLine)
		if strings.HasPrefix(out, ":") || strings.HasPrefix(out, " ") {
			t.Errorf("Clean(%q) = %q starts a command", in, out)
		}
	}
}

func TestCleanMakesOneSafeLine(t *testing.T) {
	out := Clean("hello\r\nworld\x00 \u202eevil\u2028done\xff", MaxLine)
	if out != "hello world evil done" {
		t.Errorf("Clean = %q", out)
	}
}

func TestCleanCutsLongReplies(t *testing.T) {
	long := strings.Repeat("café ", 400)
	for _, max := range []int{MaxLine, 100, 7} {
		out := Clean(long, max)
		if len(out) > max || !utf8.ValidString(out) || !strings.HasSuffix(out, "…") {
			t.Errorf("Clean(long, %d) = %d bytes %q", max, len(out), out)
		}
	}
	if Clean("short", 100) != "short" {
		t.Error("a short reply changed")
	}
}
