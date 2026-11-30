; docformat = 'rst'


;+
; Print the contents of the given log file to stdout.
;
; :Params:
;   log_filename : in, required, type=string
;     log filename to print
;-
pro ucomp_verify_dates_display_log, log_filename
  compile_opt strictarr

  log_lines = ucomp_log_filter(log_filename, /info, n_messages=n_messages)

  for i = 0L, n_messages - 1L do print, log_lines[i]
end


;+
; Expand a date range into an array of dates where the the start date is
; inclusive and the end date is exclusive, i.e., 20200101-20200107 expands to
; 20200101, 20200102, 20200103, 20200104, 20200105, and 20200106.
;
; :Returns:
;   `strarr(n_days)`
;
; :Params:
;   start_date : in, required, type=string
;     start date
;   end_date : in, required, type=string
;     end of the range, not included in the range
;
; :Keywords:
;   count : out, optional, type=long
;     set to a named variable to retrieve the number of days returned
;-
function ucomp_verify_dates_expandrange, start_date, end_date, count=n_days
  compile_opt strictarr

  start_parts = ucomp_decompose_date(start_date)
  start_jd = julday(start_parts[1], start_parts[2], start_parts[0], 0, 0, 0.0D)
  end_parts = ucomp_decompose_date(end_date)
  end_jd = julday(end_parts[1], end_parts[2], end_parts[0], 0, 0, 0.0D)

  n_days = long(end_jd - start_jd)
  days = strarr(n_days)

  for d = 0L, n_days - 1L do begin
    caldat, start_jd + d, month, day, year
    days[d] = string(year, month, day, format='(%"%04d%02d%02d")')
  endfor

  return, days
end


;+
; Verify a date or date expression.
;
; :Params:
;   date_expression : in, required, type=string
;     string representing a date, a date range with two dates separated by a
;     hyphen, or list of date expressions separated by commas
;   config_filename : in, required, type=string
;     full path to a configuration file
;-
pro ucomp_verify_dates, date_expression, config_filename
  compile_opt strictarr
  on_error, 2

  console_logger = 'ucomp/console'
  ranges = strsplit(date_expression, ',', /extract, count=n_ranges)
  mg_log, name=console_logger, logger=logger
  time_fmt = '(C(CYI4, CMOI2.2, CDI2.2, "." CHI2.2, CMI2.2, CSI2.2))'
  logger->setProperty, time_format=time_fmt

  failed_days = list()

  divider = string(bytarr(35) + (byte('-'))[0])

  for r = 0L, n_ranges - 1L do begin
    endpts = strsplit(ranges[r], '-', /extract, count=n_endpts)
    case n_endpts of
      0: ; missing range expression, just skip
      1: begin
          ucomp_verify, endpts[0], config_filename, $
                        status=status, $
                        log_filename=log_filename
          if (status gt 0L) then failed_days->add, endpts[0]
          ucomp_verify_dates_display_log, log_filename
          mg_log, divider, name=console_logger, /info
        end
      2: begin
          dates = ucomp_verify_dates_expandrange(endpts[0], endpts[1], $
                                                 count=n_dates)
          for d = 0L, n_dates - 1L do begin
            ucomp_verify, dates[d], config_filename, $
                          status=status, $
                          log_filename=log_filename
            if (status gt 0L) then failed_days->add, dates[d]
            ucomp_verify_dates_display_log, log_filename
            mg_log, divider, name=console_logger, /info
         endfor
        end
      else: message, 'invalid date expression syntax'
    endcase
  endfor

  n_failed_days = failed_days->count()

  if (n_failed_days gt 0L) then begin
    mg_log, 'failed days: %s', strjoin(failed_days->toArray(), ', '), $
            name=console_logger, /info
  endif else begin
    mg_log, 'no failed days', name=console_logger, /info
  endelse

  ; use the config file to get database login info

  config_spec_filename = filepath('ucomp.spec.cfg', $
                                  subdir=['..', '..', 'config'], $
                                  root=mg_src_root())

  options = ucomp_read_config(config_filename, spec=config_spec_filename)
  update_db = options->get('update', section='database')
  db_filename = options->get('config_filename', section='database')
  db_filename_section = options->get('config_section', section='database')

  if (keyword_set(update_db)) then begin
    ; create database object
    db = ucomp_db_connect(db_filename, db_filename_section, $
                          logger_name=console_logger)

    ; check to make sure there are no dates that are processing
    sql_query = 'select process_id, status, mlso_numfiles.obs_day from ucomp_process inner join mlso_numfiles on obsday_id=mlso_numfiles.day_id where status != "processed";'
    unprocessed_days = db->query(sql_query, count=n_unprocessed_days)
    for d = 0L, n_unprocessed_days - 1L do begin
      day = unprocessed_days[d]
      mg_log, 'process_id: %06d %10s status: %s', day.process_id, day.obs_day, day.status, $
              name=console_logger, /info
    endfor

    if (obj_valid(db)) then obj_destroy, db
  endif

  if (obj_valid(options)) then obj_destroy, options

  obj_destroy, failed_days
  mg_log, /quit
  exit, status=n_failed_days
end
