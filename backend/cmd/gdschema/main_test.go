package main

import (
	"bytes"
	"slices"
	"testing"

	"ccf/pb"
	"ccf/pb/check"

	"google.golang.org/protobuf/proto"
	"google.golang.org/protobuf/reflect/protodesc"
	"google.golang.org/protobuf/reflect/protoreflect"
	"google.golang.org/protobuf/types/descriptorpb"
)

func fixture() *descriptorpb.FileDescriptorSet {
	// 跟随引用补齐测试样本，新增依赖时无需更新文件清单。
	set := new(descriptorpb.FileDescriptorSet)
	seen := make(map[string]bool)
	var add func(protoreflect.FileDescriptor)
	add = func(f protoreflect.FileDescriptor) {
		if seen[f.Path()] {
			return
		}
		seen[f.Path()] = true
		set.File = append(set.File, protodesc.ToFileDescriptorProto(f))
		imports := f.Imports()
		for i := range imports.Len() {
			add(imports.Get(i).FileDescriptor)
		}
	}
	add(check.Wire_MOVE.Descriptor().ParentFile())
	add(pb.Wire_REQUEST.Descriptor().ParentFile())
	return set
}

func TestSchema(t *testing.T) {
	set := fixture()
	first, err := render(set)
	if err != nil {
		t.Fatal(err)
	}
	for _, part := range []string{
		`1: "ccf.Request"`, `5: "ccf.Heartbeat"`, `6: "ccf.Heartbeat"`, `301: "check.Move"`,
		`"check.Move.Point": {`, `"check.Scalars.Mode": {`, `"message":"check.Scalars"`,
		`"map":true`, `"packed":true`, `"oneof":"target"`,
	} {
		if !bytes.Contains(first, []byte(part)) {
			t.Errorf("缺少 %s", part)
		}
	}
	slices.Reverse(set.File)
	again, err := render(set)
	if err != nil || !bytes.Equal(first, again) {
		t.Fatalf("文件顺序影响输出 %v", err)
	}
}

func TestInvalidRoute(t *testing.T) {
	for _, tc := range []struct {
		name, payload string
		id            int32
	}{
		{"duplicate", "check.Move", 5},
		{"overflow", "check.Move", 65536},
		{"missing", "check.Unknown", 301},
		{"map_entry", "check.Move.MarksEntry", 301},
	} {
		t.Run(tc.name, func(t *testing.T) {
			set := fixture()
			move := set.File[0].EnumType[0].Value[1]
			move.Number = proto.Int32(tc.id)
			proto.SetExtension(move.Options, pb.E_Payload, tc.payload)
			if _, err := render(set); err == nil {
				t.Fatal("生成器接受了错误配置")
			}
		})
	}
}
