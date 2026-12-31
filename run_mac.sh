cd demo
odin run . -debug -extra-linker-flags:"-Wl,-rpath,/usr/local/lib -Wl,-rpath,/opt/homebrew/lib"
cd ../
