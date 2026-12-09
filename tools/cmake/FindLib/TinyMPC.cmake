# 固定使用已修复 rho 重复累加问题的 IntegralTinyMPC/pinycore 提交。
set(PINY_TINYMPC_REPOSITORY "https://github.com/SCNU-PIONEER/IntegralTinyMPC.git")
set(PINY_TINYMPC_REVISION c06fe37001128a787f17ba67d496d44e6d485b67)

function(piny_validate_tinympc source_dir)
  find_package(Git REQUIRED)
  execute_process(
    COMMAND "${GIT_EXECUTABLE}" -C "${source_dir}" rev-parse HEAD
    OUTPUT_VARIABLE revision OUTPUT_STRIP_TRAILING_WHITESPACE
    RESULT_VARIABLE status)
  if(NOT status EQUAL 0 OR NOT "${revision}" STREQUAL "${PINY_TINYMPC_REVISION}")
    message(FATAL_ERROR
      "TinyMPC 需要 IntegralTinyMPC/pinycore 提交 ${PINY_TINYMPC_REVISION}，当前为 '${revision}'。\n"
      "请在 ${source_dir} 中拉取 ${PINY_TINYMPC_REPOSITORY} 的 pinycore 分支并切换到该提交。")
  endif()
endfunction()

function(piny_add_tinympc)
  FetchContent_Declare(
    tinympc
    GIT_REPOSITORY ${PINY_TINYMPC_REPOSITORY}
    # 按提交固定版本，无法浅克隆，因此不设置 GIT_SHALLOW。
    GIT_TAG ${PINY_TINYMPC_REVISION}
    GIT_PROGRESS TRUE
    SOURCE_DIR "${THIRD_PARTY_DIR}/TinyMPC"
    SOURCE_SUBDIR src/tinympc)

  FetchContent_MakeAvailable(tinympc)

  # 直接编译固定版本的上游求解器源码，去掉仅供主机使用的代码生成器。
  piny_validate_tinympc("${tinympc_SOURCE_DIR}")
  get_target_property(TINYMPC_SOURCES tinympcstatic SOURCES)
  list(REMOVE_ITEM TINYMPC_SOURCES codegen.cpp)
  # 统一使用框架自带的 Eigen（Lib/Eigen3），避免上游捆绑的开发版进入同一编译单元；
  # 上游的 src 与 src/tinympc 仍是接口包含目录。
  set(PINY_TINYMPC_INCLUDES
    "${CMAKE_SOURCE_DIR}/Lib/Eigen3"
    "${tinympc_SOURCE_DIR}/src"
    "${tinympc_SOURCE_DIR}/src/tinympc")
  set_target_properties(tinympcstatic PROPERTIES
    INCLUDE_DIRECTORIES "${PINY_TINYMPC_INCLUDES}"
    INTERFACE_INCLUDE_DIRECTORIES "${PINY_TINYMPC_INCLUDES}")
  set_target_properties(tinympcstatic PROPERTIES
    SOURCES "${TINYMPC_SOURCES}"
    POSITION_INDEPENDENT_CODE OFF)

  # 仅对受影响的原始上游源文件关闭未使用变量警告；
  # 上游仍使用已弃用的 Eigen::placeholders::last，一并不再提示。
  set_property(SOURCE "${tinympc_SOURCE_DIR}/src/tinympc/admm.cpp"
    TARGET_DIRECTORY tinympcstatic
    APPEND PROPERTY COMPILE_OPTIONS -Wno-unused-variable -Wno-deprecated-declarations)

  # 仅对大量使用 Eigen 的上游源文件关闭 ABI 提示。
  set_property(SOURCE
    "${tinympc_SOURCE_DIR}/src/tinympc/rho_benchmark.cpp"
    "${tinympc_SOURCE_DIR}/src/tinympc/tiny_api.cpp"
    TARGET_DIRECTORY tinympcstatic
    APPEND PROPERTY COMPILE_OPTIONS -Wno-psabi)
endfunction()
