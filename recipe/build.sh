#!/usr/bin/env bash
set -ex

# Add compilation flags for disabling float16
export CFLAGS="${CFLAGS} -D__NO_FLOAT16"
export CPPFLAGS="${CPPFLAGS} -D__NO_FLOAT16"

# Change into the HPB module directory
cd "${SRC_DIR}/prody/proteins/hpbmodule"

# Verify Fortran compiler is set
if [ -z "${FC}" ]; then
  echo "Fortran compiler (\$FC) not set. Aborting."
  exit 1
fi

# Compile the Fortran source
"${FC}" -O3 -fPIC -c reg_tet.f

# Gather Python include & library paths
PYTHON_INCLUDE="$(${PYTHON} -c 'from distutils.sysconfig import get_python_inc; print(get_python_inc())')"
PYTHON_LIBDIR="$(${PYTHON} -c 'import sysconfig; print(sysconfig.get_config_var("LIBDIR"))')"

# Compile the C++ wrapper using the conda-provided compiler
"${CXX}" -O3 -g -fPIC -c hpbmodule.cpp -o hpbmodule.o -I"${PYTHON_INCLUDE}"

# Ensure linker can find libraries
export LIBRARY_PATH="${PREFIX}/lib:${PYTHON_LIBDIR}:${LIBRARY_PATH}"

# Link into a shared library (.so/.dylib), without libpython: the interpreter
# provides the Python symbols, and Python 3.15 ships no libpython
if [[ "$(uname)" == "Darwin" ]]; then
  "${CXX}" -dynamiclib -o hpb.so hpbmodule.o reg_tet.o \
    -lgfortran -undefined dynamic_lookup
else
  "${CXX}" -shared -Wl,-soname,hpb.so -o hpb.so hpbmodule.o reg_tet.o \
    -lgfortran
fi

# Move the shared library back into the package directory
mv hpb.so ../

# Return to the source root and install the package via pip
cd "${SRC_DIR}"
"${PYTHON}" -m pip install . --no-deps --no-build-isolation -vv
