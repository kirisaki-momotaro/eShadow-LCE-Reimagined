add_library(eshadow_jpeg SHARED recording_jpeg.cc)
if(MSVC)
  target_compile_options(eshadow_jpeg PRIVATE "$<$<NOT:$<CONFIG:Debug>>:/O2>")
else()
  target_compile_options(eshadow_jpeg PRIVATE -O3)
endif()
install(TARGETS eshadow_jpeg
  LIBRARY DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
  RUNTIME DESTINATION "${INSTALL_BUNDLE_LIB_DIR}")
