package game

import "testing"

func TestThreeSeats(t *testing.T) {
	m := Start(3)
	for round := range 3 {
		m.answer = 1
		for i := range 3 {
			seat := (round + i) % 3
			if m.Round != round || m.Current != seat {
				t.Fatalf("轮次或先手错误 %+v", m)
			}
			idx := uint32(seat % 2)
			if err := m.Choose(seat, &idx); err != nil {
				t.Fatal(err)
			}
		}
	}
	if !m.Finished || m.Round != 2 || m.Results[0].Delta != -30 || m.Results[1].Delta != 30 || m.Results[2].Delta != -30 {
		t.Fatal(m)
	}
}
