# Готовая libggml-cpu.so из llm_llamacpp требует AVX/AVX2. На процессорах без
# них (Celeron, Atom) приложение падает с «Illegal instruction» при запуске
# нейросети. Здесь это определяется при сборке, и llama.cpp собирается из
# исходников (tool/build_llama_cpu.sh) без ручных действий.
#
# Выход: NATIVE_CPU_LIBS — свои библиотеки (пусто, если нужны готовые).

set(_native_dir "${CMAKE_CURRENT_SOURCE_DIR}/native_cpu")
set(_native_ready TRUE)
foreach(_name IN ITEMS llama ggml ggml-base ggml-cpu)
  if(NOT EXISTS "${_native_dir}/lib${_name}.so")
    set(_native_ready FALSE)
  endif()
endforeach()

if(NOT _native_ready AND CMAKE_SYSTEM_PROCESSOR MATCHES "x86_64|AMD64")
  # grep: 0 — AVX2 есть, 1 — нет.
  execute_process(COMMAND grep -qw avx2 /proc/cpuinfo RESULT_VARIABLE _no_avx2)
  if(_no_avx2 EQUAL 1)
    message(WARNING "CPU без AVX2: собираю llama.cpp из исходников (10-20 минут, нужны git cmake g++ и интернет)")
    # Чистое окружение: snap-версия Flutter подсовывает свой компилятор и
    # библиотеки, а llama.cpp нужно собирать системными.
    set(_env "PATH=/usr/local/bin:/usr/bin:/bin" "HOME=$ENV{HOME}")
    foreach(_var IN ITEMS http_proxy https_proxy HTTP_PROXY HTTPS_PROXY no_proxy TMPDIR JOBS)
      if(DEFINED ENV{${_var}})
        list(APPEND _env "${_var}=$ENV{${_var}}")
      endif()
    endforeach()
    execute_process(
      COMMAND env -i ${_env} bash "${CMAKE_CURRENT_SOURCE_DIR}/../tool/build_llama_cpu.sh"
      RESULT_VARIABLE _build_result)
    if(_build_result EQUAL 0)
      set(_native_ready TRUE)
    else()
      message(WARNING "llama.cpp не собралась (${_build_result}). Приложение соберётся, но ИИ-помощник будет отключён. Запусти вручную: bash tool/build_llama_cpu.sh")
    endif()
  endif()
endif()

# Частичный набор библиотек не подставляем: смешивать со штатными нельзя.
set(NATIVE_CPU_LIBS "")
if(_native_ready)
  file(GLOB NATIVE_CPU_LIBS "${_native_dir}/lib*.so")
endif()
