# quartz-crab-runtimes

An Ada/SPARK foundation for experimenting with Java virtual-machine runtime
components.

## Bytecode interpreter subset

`Bytecode_VM` implements a bounded interpreter for the JVM instructions
`iconst_m1` through `iconst_5`, `bipush`, `iadd`, `isub`, `imul`, and
`ireturn`, with `sipush` also available. Java `int` operations use 32-bit
modular arithmetic. Invalid instructions, truncated operands, and stack
underflow/overflow are returned as explicit execution statuses.

`Bytecode_Verifier` performs bounded structural verification before execution:
it checks supported instruction encodings, operand truncation, stack depth,
branch targets, and fall-through edges for integer branches and `goto`.

This is a small, independently written subset based on JVM instruction
semantics; it is not a full OpenJDK/HotSpot port. It does not parse class files,
verify stack-map frames, or implement control flow, method calls, exceptions,
or garbage collection.

The opcode definitions and stack effects were cross-checked against the
[OpenJDK HotSpot bytecode table](https://github.com/openjdk/jdk/blob/master/src/hotspot/share/interpreter/bytecodes.cpp).

Build and run the test program with GNAT:

```sh
gprbuild -P bytecode_vm.gpr
./bin/test_bytecode_vm
```

Run SPARK flow and proof checks with:

```sh
gnatprove -P bytecode_vm.gpr --mode=prove
```
