package room

import (
	"encoding/json"
	"fmt"
	"slices"
	"strings"
	"unicode"
	"unicode/utf8"
)

type Kind int

const (
	Other Kind = iota
	Identity
	Banner
	Console
	Failure
	Message
	Direct
	Join
	Leave
	Peers
)

type Peer struct {
	ID     string
	Name   string
	Nick   string
	Key    string
	Proven bool
}

type Event struct {
	Kind    Kind
	ID      string
	Sender  string
	Nick    string
	Text    string
	Online  int
	Mention bool
	Peers   []Peer
}

const (
	MaxLine   = 880
	Interface = 1
)

type Reader struct {
	peers []Peer
}

func (r *Reader) Parse(line []byte) []Event {
	var head struct {
		T string `json:"t"`
	}
	if err := json.Unmarshal(line, &head); err != nil {
		return []Event{{Kind: Other, Text: "a line that isn't a JSON object"}}
	}
	events, err := r.parse(head.T, line)
	if err != nil {
		return []Event{{Kind: Other, Text: fmt.Sprintf("couldn't read a %q line", head.T)}}
	}
	return events
}

func (r *Reader) parse(t string, line []byte) ([]Event, error) {
	switch t {
	case "hello":
		var m struct {
			V       int    `json:"v"`
			Version string `json:"version"`
		}
		if err := json.Unmarshal(line, &m); err != nil {
			return nil, err
		}
		if m.V != Interface {
			return []Event{{Kind: Failure, Text: fmt.Sprintf("chat %s speaks version %d of its JSON interface, not %d", m.Version, m.V, Interface)}}, nil
		}
		return []Event{{Kind: Other, Text: "chat " + m.Version}}, nil
	case "identity":
		var m struct {
			Fingerprint string `json:"fingerprint"`
		}
		if err := json.Unmarshal(line, &m); err != nil {
			return nil, err
		}
		return []Event{{Kind: Identity, Text: "signing as " + m.Fingerprint}}, nil
	case "ready", "moved":
		r.peers = nil
		return []Event{{Kind: Banner, Text: "in the room"}}, nil
	case "error":
		var m struct {
			Text string `json:"text"`
		}
		err := json.Unmarshal(line, &m)
		return []Event{{Kind: Failure, Text: m.Text}}, err
	case "peers":
		return r.list(line)
	case "line":
		return r.said(line)
	}
	return nil, nil
}

func (r *Reader) list(line []byte) ([]Event, error) {
	var m struct {
		List []struct {
			ID          string `json:"id"`
			Name        string `json:"name"`
			Nick        string `json:"nick"`
			Signed      string `json:"signed"`
			Fingerprint string `json:"fingerprint"`
		} `json:"list"`
	}
	if err := json.Unmarshal(line, &m); err != nil {
		return nil, err
	}
	now := make([]Peer, 0, len(m.List))
	for _, p := range m.List {
		now = append(now, Peer{ID: p.ID, Name: p.Name, Nick: p.Nick,
			Key: strings.ReplaceAll(p.Fingerprint, " ", ""), Proven: p.Signed == "verified"})
	}
	has := func(peers []Peer, id string) bool {
		return slices.ContainsFunc(peers, func(p Peer) bool { return p.ID == id })
	}
	var events []Event
	online := len(r.peers) + 1
	for _, p := range r.peers {
		if !has(now, p.ID) {
			online--
			events = append(events, Event{Kind: Leave, ID: p.ID, Sender: p.Name, Nick: p.Nick, Online: online})
		}
	}
	for _, p := range now {
		if !has(r.peers, p.ID) {
			online++
			events = append(events, Event{Kind: Join, ID: p.ID, Sender: p.Name, Nick: p.Nick, Online: online})
		}
	}
	r.peers = now
	return append(events, Event{Kind: Peers, Peers: now}), nil
}

func (r *Reader) said(line []byte) ([]Event, error) {
	var m struct {
		Kind    string `json:"kind"`
		Text    string `json:"text"`
		From    string `json:"from"`
		Nick    string `json:"nick"`
		Mine    bool   `json:"mine"`
		Direct  bool   `json:"direct"`
		Mention bool   `json:"mention"`
	}
	if err := json.Unmarshal(line, &m); err != nil {
		return nil, err
	}
	if m.Kind != "message" {
		return []Event{{Kind: Console, Text: m.Text}}, nil
	}
	if m.Mine {
		return nil, nil
	}
	ev := Event{Kind: Message, ID: m.From, Sender: m.Nick, Nick: m.Nick, Text: m.Text, Mention: m.Mention}
	if i := slices.IndexFunc(r.peers, func(p Peer) bool { return p.ID == m.From }); i >= 0 {
		ev.Sender = r.peers[i].Name
	}
	if m.Direct {
		ev.Kind = Direct
	}
	return []Event{ev}, nil
}

func Clean(s string, max int) string {
	var b strings.Builder
	space := false
	for _, r := range s {
		switch {
		case r == utf8.RuneError:
			continue
		case unicode.IsSpace(r):
			space = b.Len() > 0
			continue
		case unicode.IsControl(r), unicode.In(r, unicode.Cf, unicode.Co, unicode.Cs):
			continue
		}
		if space {
			b.WriteByte(' ')
			space = false
		}
		b.WriteRune(r)
	}
	return truncate(strings.TrimLeft(b.String(), ": "), max)
}

func truncate(s string, max int) string {
	const more = "…"
	if len(s) <= max {
		return s
	}
	if max <= len(more) {
		return ""
	}
	cut := max - len(more)
	for cut > 0 && !utf8.RuneStart(s[cut]) {
		cut--
	}
	if i := strings.LastIndexByte(s[:cut], ' '); i > cut*2/3 {
		cut = i
	}
	return strings.TrimRight(s[:cut], " ") + more
}
