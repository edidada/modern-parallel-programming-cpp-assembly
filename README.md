# Apress Source Code

This repository accompanies [*Modern Parallel Programming with C++ and Assembly Language*](https://link.springer.com/book/10.1007/978-1-4842-7918-2) by Daniel Kusswurm (Apress, 2022).

[comment]: #cover
![Cover image](978-1-4842-7917-5.jpg)

Download the files as a zip using the green button, or clone the repository to your machine using Git.

## Building the examples with CMake

Every example also builds with CMake, which is convenient for compiling the whole
book in one go and is what the GitHub Actions workflow uses. The examples need
Windows and Visual Studio 2022 (MSVC plus MASM), because they use MSVC intrinsics
and MASM syntax.

```powershell
cmake -S . -B build -G "Visual Studio 17 2022" -A x64
cmake --build build --config Release --parallel
ctest --test-dir build -C Release --output-on-failure
```

Use the Visual Studio generator that matches your installation (`cmake --help` lists
them, newest first); the CI workflow picks the default generator of the runner image.

- Each `Chapter*/*/*.vcxproj` is read as the manifest of an example: its
  `ClCompile`/`MASM` items become the source list and its
  `EnableEnhancedInstructionSet` setting selects `/arch:AVX`, `/arch:AVX2` or
  `/arch:AVX512`. New examples therefore need no CMake change.
- All examples are built. A `ctest` test is only registered when the host CPU and
  operating system support the instruction set the example was written for;
  `cmake -DMPP_DETECT_HOST_ISA=OFF` assumes AVX-512 and runs everything.
- Tests run with the example directory as working directory, so the
  `../../Data/*.png` inputs and the generated result images end up where the
  book expects them. `-DMPP_TEST_TIMEOUT=<seconds>` changes the per-test limit
  (default 600).

## Learning path

New to the code? [`docs/learning-path.md`](docs/learning-path.md) explains the
directory and naming conventions, maps every chapter and example to what it
demonstrates, and gives a staged reading order from the first SIMD example to
the hand-written MASM versions and the benchmark chapter.

## Releases

Release v1.0 corresponds to the code in the published book, without corrections or updates.

## Contributions

See the file Contributing.md for more information on how you can contribute to this repository.