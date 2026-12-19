# quartz-crab-runtimes

An Ada/SPARK foundation for experimenting with Java virtual-machine runtime
components.

## Bytecode interpreter subset

`Bytecode_VM.Execute` implements the basic integer instruction subset.
`Bytecode_VM.Execute_Methods` adds bounded method frames, integer local
variables (`iload`, `istore`, and their `_0` through `_3` forms), `invokestatic`,
`ireturn`, and void `return`. Method arguments are copied into locals in order;
each call has an independent operand stack and locals. The method table is a
small test/runtime model, not a JVM class-file constant pool; the `invokestatic`
operand is treated as a one-based method-table identifier.

The call stack, operand stacks, local-variable arrays, program lengths, and
method table have fixed limits. Java `int` arithmetic uses 32-bit modular
arithmetic. Invalid instructions, missing methods, invalid local indices,
truncated operands, return mismatches, and stack/frame overflows produce
explicit execution statuses.

`Bytecode_Verifier` performs bounded structural verification before execution:
it checks supported instruction encodings, operand truncation, stack depth,
branch targets, and fall-through edges for integer branches and `goto`.
The verifier has not yet been extended to method calls or local-variable
instructions; those are guarded by the runtime checks in `Execute_Methods`.

`Class_File_Reader.Parse_Constant_Pool` reads the class-file magic, version, and
bounded constant pool (up to 4 KiB input and 127 entries). It checks supported
entry references and the two-slot encoding for `long`/`double` constants, then
returns the offset where class access flags begin. UTF-8 bytes are retained as
raw slices; modified UTF-8 decoding, fields, methods, attributes, and class
loading into executable VM methods are not implemented yet.

This is a small, independently written subset based on JVM instruction
semantics; it is not a full OpenJDK/HotSpot port. It does not verify stack-map
frames or implement instance calls, exceptions, or garbage collection.

The opcode definitions and stack effects were cross-checked against the
[OpenJDK HotSpot bytecode table](https://github.com/openjdk/jdk/blob/master/src/hotspot/share/interpreter/bytecodes.cpp).
The class-file structure follows the parser's constant-pool layout in
[OpenJDK HotSpot](https://github.com/openjdk/jdk/blob/master/src/hotspot/share/classfile/classFileParser.cpp).

Build and run the test program with GNAT:

```sh
gprbuild -P bytecode_vm.gpr
./bin/test_bytecode_vm
```

Run SPARK flow and proof checks with:

```sh
gnatprove -P bytecode_vm.gpr --mode=prove
```

## Optional JNI bridge

On Linux, `make jni` builds `lib/libquartz_jni.so` and `lib/libquartz_core.so`
using GNAT, GPRbuild, a C compiler and the JDK at `JAVA_HOME`. The bridge
supports the bounded, single-method `Execute` integer-bytecode subset only; it
does not execute class files or provide a sandbox. The Java API in
`0200134/jesus-snoak` loads it explicitly via `java.library.path`.
