; docformat = 'rst'

function ucomp_read_metadata_fixes_ut::test_read
  compile_opt strictarr

  filename = filepath('20261123.mid_issue.ucomp.csv', root=mg_src_root())
  fixes = ucomp_read_metadata_fixes(filename, error=error)
  n_lines = file_lines(filename)

  assert, error eq 0, 'error returned by read: %d', error
  assert, n_elements(fixes) eq n_lines, $
          'wrong number of fixes: %d != %', n_elements(fixes), n_lines

  test_fix = fixes[0]
  fix_tag_names = ['FILENAME', 'EXTENSION', 'KEYWORD_NAME', 'KEYWORD_VALUE']
  assert, array_equal(tag_names(test_fix), fix_tag_names), 'wrong field names'
  assert, test_fix.filename eq '20261123.000939.44.ucomp.1074.l0.fts'
  assert, test_fix.extension eq 0
  assert, test_fix.keyword_name eq 'WAVOFF'
  assert, test_fix.keyword_value eq '2.2150000'

  test_fix = fixes[1]
  assert, test_fix.filename eq '20261123.000939.44.ucomp.1074.l0.fts'
  assert, test_fix.extension eq 1
  assert, test_fix.keyword_name eq 'DATA'
  assert, test_fix.keyword_value eq 'NaN'

  return, 1
end


function ucomp_read_metadata_fixes_ut::init, _extra=e
  compile_opt strictarr

  if (~self->UCoMPutTestCase::init(_extra=e)) then return, 0

  
  self->addTestingRoutine, ['ucomp_read_metadata_fixes'], $
                           /is_function

  return, 1
end


pro ucomp_read_metadata_fixes_ut__define
  compile_opt strictarr

  define = {ucomp_read_metadata_fixes_ut, inherits UCoMPutTestCase}
end
