; docformat = 'rst'

function  ucomp_data_oc31a_ut::test_basic
  compile_opt strictarr

  mkhdr, primary_header, 2, [1280, 1024, 4, 2]
  ucomp_addpar, primary_header, 'OCCLTRID', '31', $
                comment='occulter value'

  ucomp_data_oc31a, primary_header, ext_data, ext_headers

  assert, ucomp_getpar(primary_header, 'OCCLTRID') eq '31A', $
          'uncorrected OCCLTRID value'

  return, 1
end


function ucomp_data_oc31a_ut::init, _extra=e
  compile_opt strictarr

  if (~self->UCoMPutTestCase::init(_extra=e)) then return, 0

  self->addTestingRoutine, ['ucomp_data_oc31a']
  

  return, 1
end


pro ucomp_data_oc31a_ut__define
  compile_opt strictarr

  define = {ucomp_data_oc31a_ut, inherits UCoMPutTestCase}
end
