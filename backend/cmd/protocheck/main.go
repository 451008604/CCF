// protocheck 在临时目录和无头 Godot 交换二进制帧，不给游戏注册测试路由。
package main

import (
	"encoding/binary"
	"fmt"
	"log"
	"math"
	"os"

	"ccf/pb/check"

	"google.golang.org/protobuf/proto"
)

func sample() *check.Move {
	return &check.Move{
		Position: &check.Move_Point{X: 1.25, Y: -3.5}, Running: true, Tick: proto.Uint32(0),
		Trail:  []*check.Move_Point{{}, {X: -2, Y: 5}},
		Marks:  map[string]*check.Move_Point{"起点": {X: 8}, "": {}},
		Target: &check.Move_Id{Id: 0},
		Data: &check.Scalars{
			Steps: []int32{math.MinInt32, 0, -1, math.MaxInt32}, Clocks: []uint64{0, math.MaxUint64},
			Modes: []check.Scalars_Mode{check.Scalars_BACK, check.Scalars_WALK, check.Scalars_FLY, 77},
			Names: map[int32]string{-1: "左", 0: ""}, Flags: map[bool]uint32{true: 1, false: 0},
			Blob: []byte{0, 128, 255}, Signed: math.MinInt64, Unsigned: math.MaxUint64, Delta: math.MinInt64,
			Fixed: math.MaxUint32, Offset: math.MinInt32, Distance: math.MaxInt64, Speed: 1.0 / 3.0,
			Weights: []float32{0, 2.25, -1.125}, Switches: []bool{true, false},
			Ready: proto.Bool(false), Note: proto.String(""), Labels: []string{"", "中文", "\ufeff🚀"}, Mode: check.Scalars_BACK,
		},
	}
}

func main() {
	if len(os.Args) != 2 {
		log.Fatal("需要 write 或 verify")
	}
	const id = uint16(check.Wire_MOVE)
	want := sample()
	switch os.Args[1] {
	case "write":
		payload, err := proto.MarshalOptions{Deterministic: true}.Marshal(want)
		if err != nil {
			log.Fatal(err)
		}
		frame := binary.LittleEndian.AppendUint16(nil, id)
		frame = binary.LittleEndian.AppendUint16(frame, uint16(len(payload)))
		if err = os.WriteFile("go_move.bin", append(frame, payload...), 0600); err != nil {
			log.Fatal(err)
		}
	case "verify":
		raw, err := os.ReadFile("gd_move.bin")
		if err != nil {
			log.Fatal(err)
		}
		if len(raw) < 4 || binary.LittleEndian.Uint16(raw) != id || int(binary.LittleEndian.Uint16(raw[2:])) != len(raw)-4 {
			log.Fatal("帧头不匹配")
		}
		got := new(check.Move)
		if err = proto.Unmarshal(raw[4:], got); err != nil {
			log.Fatal(err)
		}
		// Godot 必须修改坐标和目标，不能原样回送收到的字节。
		want.Position.X = -9.75
		want.Running = false
		want.Target = &check.Move_Name{Name: "终点"}
		want.Data.Signed = math.MaxInt64
		if !proto.Equal(got, want) {
			log.Fatalf("Godot 编码与预期不符\n收到 %v\n预期 %v", got, want)
		}
		fmt.Println("CCF_PROTO_OK Go -> Godot -> Go")
	default:
		log.Fatal("需要 write 或 verify")
	}
}
