; docformat = 'rst'

function ucomp_data_zr_comment_ut::test_basic
  compile_opt strictarr

  ext_headers = list()
  n_extensions = 3L
  tolerance = 0.001

  standard_sgsrazr = -21.4
  standard_sgsdeczr = 50.5
  updated_razr_comment = '[arcsec] SGS RA zero point'
  updated_deczr_comment = '[arcsec] SGS DEC zero point'

  for e = 1L, n_extensions do begin
    mkhdr, header, 2, [1280, 1024, 4, 2]
    ucomp_addpar, header, 'SGSRAZR', standard_sgsrazr, $
                  comment='[V] SGS RA zero point'
    ucomp_addpar, header, 'SGSDECZR', standard_sgsdeczr, $
                  comment='[V] SGS DEC zero point'
    ext_headers->add, header
  endfor

  ucomp_data_zr_comment, primary_header, ext_data, ext_headers

  for e = 1L, n_extensions do begin
    sgsrazr = ucomp_getpar(ext_headers[e - 1], 'SGSRAZR', comment=razr_comment)
    assert, abs(sgsrazr - standard_sgsrazr) lt tolerance
    assert, razr_comment eq updated_razr_comment
    sgsdeczr = ucomp_getpar(ext_headers[e - 1], 'SGSDECZR', comment=deczr_comment)
    assert, abs(sgsdeczr - standard_sgsdeczr) lt tolerance
    assert, deczr_comment eq updated_deczr_comment
  endfor

  obj_destroy, ext_headers

  return, 1
end


function ucomp_data_zr_comment_ut::init, _extra=e
  compile_opt strictarr

  if (~self->UCoMPutTestCase::init(_extra=e)) then return, 0

  self->addTestingRoutine, ['ucomp_data_zr_comment']
  

  return, 1
end


pro ucomp_data_zr_comment_ut__define
  compile_opt strictarr

  define = {ucomp_data_zr_comment_ut, inherits UCoMPutTestCase}
end
