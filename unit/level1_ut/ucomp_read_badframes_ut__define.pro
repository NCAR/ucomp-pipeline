; docformat = 'rst'

function ucomp_read_badframes_ut::test_old_style
  compile_opt strictarr

  filename = filepath('20220311.ucomp.badframes.csv', $
                      subdir='level1_ut', $
                      root=self.root)
  badframes = ucomp_read_badframes(filename)

  test_frame = badframes[0]
  tags = ['FILENAME', 'CAMERA', 'EXTENSION', 'POLSTATE']
  assert, array_equal(tag_names(test_frame), tags), 'wrong tag names'

  assert, test_frame.filename eq '20220311.172047.40.ucomp.637.l0.fts'
  assert, test_frame.camera eq 1
  assert, test_frame.extension eq 13
  assert, test_frame.polstate eq 1

  return, 1
end


function ucomp_read_badframes_ut::test_new_style
  compile_opt strictarr

  filename = filepath('20261207.ucomp.badframes.dat', $
                      subdir='level1_ut', $
                      root=self.root)
  badframes = ucomp_read_badframes(filename)

  test_frame = badframes[0]

  assert, test_frame.filename eq '20261207.211627.94.ucomp.l0.fts'
  assert, test_frame.camera eq 0
  assert, test_frame.extension eq 10
  assert, test_frame.polstate eq 0

  return, 1
end


function ucomp_read_badframes_ut::init, _extra=e
  compile_opt strictarr

  if (~self->UCoMPutTestCase::init(_extra=e)) then return, 0

  
  self->addTestingRoutine, ['ucomp_read_badframes'], $
                           /is_function

  return, 1
end


pro ucomp_read_badframes_ut__define
  compile_opt strictarr

  define = {ucomp_read_badframes_ut, inherits UCoMPutTestCase}
end
