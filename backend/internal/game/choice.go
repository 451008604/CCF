// Package game 实现二选一示例。座位由房间分配，对局只处理座号。
package game

import (
	"errors"
	"math/rand/v2"
)

type Result struct {
	Choice int32
	Delta  int32
}

type Match struct {
	Round, Last, Current int
	Results              []Result
	answer               uint32
	Finished             bool
}

func Start(count int) *Match {
	m := &Match{Results: make([]Result, count)}
	m.newRound()
	return m
}

func (m *Match) newRound() {
	m.answer = rand.Uint32N(2)
	for i := range m.Results {
		m.Results[i].Choice = -1
	}
	m.Current = m.Round
}

func (m *Match) Choose(seat int, idx *uint32) error {
	if m.Finished {
		return errors.New("对局已结束")
	}
	if seat != m.Current {
		return errors.New("未轮到你的回合")
	}
	if idx == nil || *idx > 1 {
		return errors.New("选择无效")
	}
	r := &m.Results[seat]
	r.Choice = int32(*idx)
	if *idx == m.answer {
		r.Delta += 10
	} else {
		r.Delta -= 10
	}
	m.Last = seat
	m.Current = (seat + 1) % len(m.Results)
	// 回到本轮首位时，全员已选过。每轮先手顺移一座。
	if m.Current == m.Round {
		if m.Round+1 == len(m.Results) {
			m.Finished = true
			for i := range m.Results {
				m.Results[i].Choice = -1
			}
		} else {
			m.Round++
			m.newRound()
		}
	}
	return nil
}
