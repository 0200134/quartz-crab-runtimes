JAVA_HOME ?= $(shell dirname $$(dirname $$(readlink -f $$(command -v javac))))

.PHONY: jni
jni:
	gprbuild -P quartz_jni.gpr
	$(CC) -std=c11 -Wall -Wextra -Werror -fPIC -shared \
	  -I"$(JAVA_HOME)/include" -I"$(JAVA_HOME)/include/linux" \
	  jni/quartz_jni.c -Llib -lquartz_core -Wl,-rpath,'$$ORIGIN' \
	  -o lib/libquartz_jni.so
