#!/bin/bash

#build script

set -e

echo "=== Building Olen Framework ==="
echo

#colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m' #no color

#check if cobc is installed
if ! command -v cobc &> /dev/null; then
    echo "Error: GnuCOBOL (cobc) not found. Please install GnuCOBOL first."
    echo "  Ubuntu/Debian: sudo apt-get install gnucobol"
    echo "  macOS: brew install gnucobol"
    exit 1
fi

echo -e "${BLUE}Compiler:${NC} $(cobc --version | head -n1)"
echo

#create output directory
mkdir -p build
cd build

echo -e "${BLUE}1. Compiling C HTTP Runtime...${NC}"
gcc -c ../c-runtime/olen_http_runtime.c -o olen_http_runtime.o
echo -e "${GREEN}✓${NC} olen_http_runtime.o"

echo
echo -e "${BLUE}2. Compiling COBOL Framework Modules...${NC}"
cobc -c -free ../olen/olen-main.cbl -I ../olen
echo -e "${GREEN}✓${NC} olen-main.o"

cobc -c -free ../olen/olen-routing.cbl -I ../olen
echo -e "${GREEN}✓${NC} olen-routing.o"

cobc -c -free ../olen/olen-middleware.cbl -I ../olen
echo -e "${GREEN}✓${NC} olen-middleware.o"

cobc -c -free ../olen/olen-http.cbl -I ../olen
echo -e "${GREEN}✓${NC} olen-http.o"

cobc -c -free ../olen/olen-validation.cbl -I ../olen
echo -e "${GREEN}✓${NC} olen-validation.o"

cobc -c -free ../olen/olen-plugin.cbl -I ../olen
echo -e "${GREEN}✓${NC} olen-plugin.o"

echo
echo -e "${GREEN}=== Build Complete! ===${NC}"
echo
echo "Framework compiled successfully in 'build/' directory."
echo
echo "To build your application:"
echo "  cobc -x -free your-app.cbl \\"
echo "    build/olen-main.o build/olen-routing.o build/olen-middleware.o \\"
echo "    build/olen-http.o build/olen-validation.o build/olen-plugin.o \\"
echo "    build/olen_http_runtime.o -I olen -o your-app"

