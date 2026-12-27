// 从已生成的 Go 描述符导出 Godot 编解码表，不再手写第二套字段号。
package main

import (
	"fmt"
	"os"
	"strings"

	"ccf/pb"
	"google.golang.org/protobuf/reflect/protoreflect"
)

func main() {
	file := pb.File_room_proto
	var buf strings.Builder
	fmt.Fprintln(&buf, "# 由 protocol/room.proto 生成。修改后在仓库根目录执行 make proto。")
	fmt.Fprintln(&buf, "extends RefCounted")
	for i := range file.Enums().Len() {
		enum := file.Enums().Get(i)
		fmt.Fprintf(&buf, "\nenum %s {\n", enum.Name())
		for j := range enum.Values().Len() {
			v := enum.Values().Get(j)
			fmt.Fprintf(&buf, "\t%s = %d,\n", v.Name(), v.Number())
		}
		fmt.Fprintln(&buf, "}")
	}
	fmt.Fprintln(&buf, "\n# 字段号 -> [字典键、类型、是否为列表、是否有显式存在性]")
	fmt.Fprintln(&buf, "const SCHEMA := {")
	for i := range file.Messages().Len() {
		m := file.Messages().Get(i)
		fmt.Fprintf(&buf, "\t%q: {\n", m.Name())
		for j := range m.Fields().Len() {
			f := m.Fields().Get(j)
			kind := f.Kind().String()
			switch f.Kind() {
			case protoreflect.MessageKind:
				kind = string(f.Message().Name())
			case protoreflect.EnumKind:
				kind = "uint32"
			case protoreflect.StringKind, protoreflect.Uint32Kind, protoreflect.Sint32Kind, protoreflect.Sint64Kind:
			default:
				panic("Godot 未支持字段 " + string(f.FullName()))
			}
			if f.IsMap() || f.IsPacked() {
				panic("Godot 未支持 map 和 packed 字段")
			}
			fmt.Fprintf(&buf, "\t\t%d: [%q, %q, %t, %t],\n", f.Number(), f.JSONName(), kind, f.IsList(), f.HasPresence())
		}
		fmt.Fprintln(&buf, "\t},")
	}
	fmt.Fprintln(&buf, "}")
	if err := os.WriteFile("../frontend_gd/scripts/core/room_schema.gd", []byte(buf.String()), 0644); err != nil {
		panic(err)
	}
}
