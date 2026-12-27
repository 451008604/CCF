// 一次编译整个协议目录，Go 与 Godot 使用同一份 protoc 描述符。
package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io/fs"
	"log"
	"maps"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strings"

	"google.golang.org/protobuf/proto"
	"google.golang.org/protobuf/reflect/protodesc"
	pr "google.golang.org/protobuf/reflect/protoreflect"
	"google.golang.org/protobuf/reflect/protoregistry"
	"google.golang.org/protobuf/types/descriptorpb"
	"google.golang.org/protobuf/types/dynamicpb"
)

const source = "../protocol"
const output = "../frontend_gd/scripts/core/protocol_schema.gd"

func main() {
	if err := generate(); err != nil {
		log.Fatal(err)
	}
}

func generate() error {
	tmp, err := os.MkdirTemp("", "ccf-schema-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(tmp)
	// 部分独立安装的 protoc 没有附带 include 目录。直接提供官方描述符。
	builtins := &descriptorpb.FileDescriptorSet{File: []*descriptorpb.FileDescriptorProto{
		protodesc.ToFileDescriptorProto(descriptorpb.File_google_protobuf_descriptor_proto),
	}}
	raw, err := proto.Marshal(builtins)
	if err != nil {
		return err
	}
	if err = os.WriteFile(filepath.Join(tmp, "builtin.bin"), raw, 0600); err != nil {
		return err
	}
	args := []string{
		"-I.", "--include_imports",
		"--descriptor_set_in=" + filepath.Join(tmp, "builtin.bin"),
		"--descriptor_set_out=" + filepath.Join(tmp, "all.bin"),
		"--go_out=" + tmp, "--go_opt=module=ccf/pb",
	}
	err = fs.WalkDir(os.DirFS(source), ".", func(path string, d fs.DirEntry, err error) error {
		if err == nil && !d.IsDir() && strings.HasSuffix(path, ".proto") {
			args = append(args, path)
		}
		return err
	})
	if err != nil {
		return err
	}
	cmd := exec.Command("protoc", args...)
	cmd.Dir = source
	cmd.Stderr = os.Stderr
	if err = cmd.Run(); err != nil {
		return err
	}
	raw, err = os.ReadFile(filepath.Join(tmp, "all.bin"))
	if err != nil {
		return err
	}
	var set descriptorpb.FileDescriptorSet
	if err = proto.Unmarshal(raw, &set); err != nil {
		return err
	}
	gd, err := render(&set)
	if err != nil {
		return err
	}
	// 所有类型和路由通过校验后才更新工程文件。
	err = fs.WalkDir(os.DirFS(tmp), ".", func(path string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() || !strings.HasSuffix(path, ".pb.go") {
			return err
		}
		b, err := os.ReadFile(filepath.Join(tmp, path))
		if err != nil {
			return err
		}
		dest := filepath.Join("pb", path)
		if err = os.MkdirAll(filepath.Dir(dest), 0755); err != nil {
			return err
		}
		return write(dest, b)
	})
	if err != nil {
		return err
	}
	return write(output, gd)
}

func write(path string, b []byte) error {
	if old, err := os.ReadFile(path); err == nil && bytes.Equal(old, b) {
		return nil
	}
	return os.WriteFile(path, b, 0644)
}

type field struct {
	Name     string `json:"name"`
	Kind     string `json:"kind"`
	Message  string `json:"message,omitempty"`
	Oneof    string `json:"oneof,omitempty"`
	Presence bool   `json:"presence,omitzero"`
	List     bool   `json:"list,omitzero"`
	Packed   bool   `json:"packed,omitzero"`
	Map      bool   `json:"map,omitzero"`
}

func describe(f pr.FieldDescriptor) field {
	item := field{
		Name: f.JSONName(), Kind: f.Kind().String(),
		List: f.IsList(), Packed: f.IsPacked(), Map: f.IsMap(), Presence: f.HasPresence(),
	}
	if f.Message() != nil {
		item.Message = string(f.Message().FullName())
	}
	// proto3 optional 由编译器合成 oneof，不能作为用户声明的互斥组处理。
	if o := f.ContainingOneof(); o != nil && !o.IsSynthetic() {
		item.Oneof = string(o.Name())
	}
	return item
}

type schema struct {
	messages map[pr.FullName]pr.MessageDescriptor
	enums    map[pr.FullName]pr.EnumDescriptor
}

func (s *schema) collect(messages pr.MessageDescriptors, enums pr.EnumDescriptors) {
	for i := range enums.Len() {
		e := enums.Get(i)
		s.enums[e.FullName()] = e
	}
	for i := range messages.Len() {
		m := messages.Get(i)
		s.messages[m.FullName()] = m
		s.collect(m.Messages(), m.Enums())
	}
}

// 不依赖上一次生成的 Go 类型，首次生成和新增文件也能识别自定义选项。
func routes(s schema, files *protoregistry.Files) (map[pr.EnumNumber]string, error) {
	types := dynamicpb.NewTypes(files)
	ext, err := types.FindExtensionByName("ccf.payload")
	if err != nil {
		return nil, err
	}
	result := make(map[pr.EnumNumber]string)
	for _, name := range slices.Sorted(maps.Keys(s.enums)) {
		values := s.enums[name].Values()
		for i := range values.Len() {
			v := values.Get(i)
			raw, err := proto.Marshal(v.Options())
			if err != nil {
				return nil, err
			}
			opts := dynamicpb.NewMessage(ext.TypeDescriptor().ContainingMessage())
			if err = (proto.UnmarshalOptions{Resolver: types}).Unmarshal(raw, opts); err != nil {
				return nil, err
			}
			if !proto.HasExtension(opts, ext) {
				continue
			}
			payload := proto.GetExtension(opts, ext).(string)
			id := v.Number()
			m := s.messages[pr.FullName(payload)]
			if m == nil || m.IsMapEntry() {
				return nil, fmt.Errorf("%s 指定了未知消息 %q", v.FullName(), payload)
			}
			if id < 1 || id > 65535 || result[id] != "" {
				return nil, fmt.Errorf("%s 的消息号 %d 越界或重复", v.FullName(), id)
			}
			result[id] = payload
		}
	}
	return result, nil
}

func render(set *descriptorpb.FileDescriptorSet) ([]byte, error) {
	files, err := protodesc.NewFiles(set)
	if err != nil {
		return nil, err
	}
	s := schema{messages: make(map[pr.FullName]pr.MessageDescriptor), enums: make(map[pr.FullName]pr.EnumDescriptor)}
	files.RangeFiles(func(f pr.FileDescriptor) bool {
		if f.Path() != "google/protobuf/descriptor.proto" {
			s.collect(f.Messages(), f.Enums())
		}
		return true
	})
	ids, err := routes(s, files)
	if err != nil {
		return nil, err
	}
	var b bytes.Buffer
	fmt.Fprintln(&b, "# 由 make proto 生成，请修改 protocol 目录中的 .proto 文件。\nextends RefCounted")
	fmt.Fprintln(&b, "\nconst TYPES := {")
	for _, id := range slices.Sorted(maps.Keys(ids)) {
		fmt.Fprintf(&b, "\t%d: %q,\n", id, ids[id])
	}
	fmt.Fprintln(&b, "}\n\nconst ENUMS := {")
	for _, name := range slices.Sorted(maps.Keys(s.enums)) {
		fmt.Fprintf(&b, "\t%q: {\n", name)
		values := s.enums[name].Values()
		for i := range values.Len() {
			v := values.Get(i)
			fmt.Fprintf(&b, "\t\t%q: %d,\n", v.Name(), v.Number())
		}
		fmt.Fprintln(&b, "\t},")
	}
	fmt.Fprintln(&b, "}\n\nconst SCHEMA := {")
	for _, name := range slices.Sorted(maps.Keys(s.messages)) {
		fmt.Fprintf(&b, "\t%q: {\n", name)
		fields := s.messages[name].Fields()
		for i := range fields.Len() {
			f := fields.Get(i)
			encoded, err := json.Marshal(describe(f))
			if err != nil {
				return nil, err
			}
			fmt.Fprintf(&b, "\t\t%d: %s,\n", f.Number(), encoded)
		}
		fmt.Fprintln(&b, "\t},")
	}
	fmt.Fprintln(&b, "}")
	return b.Bytes(), nil
}
