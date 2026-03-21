cmake_minimum_required(VERSION 3.21)
project(jfp_accel LANGUAGES CXX)

option(JFP_ENABLE_CUDA "Build CUDA acceleration" OFF)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

add_library(jfp_accel STATIC
    src/jfp_accel.cpp
)

target_include_directories(jfp_accel PUBLIC include)

if(JFP_ENABLE_CUDA)
    enable_language(CUDA)
    set(CMAKE_CUDA_STANDARD 17)
    set(CMAKE_CUDA_STANDARD_REQUIRED ON)
    target_sources(jfp_accel PRIVATE src/jfp_accel_cuda.cu)
    target_compile_definitions(jfp_accel PUBLIC JFP_WITH_CUDA=1)
    set_target_properties(jfp_accel PROPERTIES CUDA_SEPARABLE_COMPILATION ON)
endif()

add_executable(jfp_accel_demo examples/benchmark_main.cpp)
target_link_libraries(jfp_accel_demo PRIVATE jfp_accel)
