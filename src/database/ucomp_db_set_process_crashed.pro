; docformat = 'rst'

;+
; Set the process status for the day to "crashed" Inserts the day, if there
; isn't already a row for the given date.
;
; :Keywords:
;   run : in, required, type=object
;     UCoMP run object
;   status : out, optional, type=long
;     set to a named variable to retrieve the status of the database connection,
;     0 for success
;-
pro ucomp_db_set_process_crashed, run=run, status=status
  compile_opt strictarr

  ; connect to the database
  db = ucomp_db_connect(run->config('database/config_filename'), $
                        run->config('database/config_section'), $
                        logger_name=run.logger_name, $
                        log_statements=run->config('database/log_statements'), $
                        status=status)
  if (status ne 0) then goto, done

  ; get the observing day index for the date
  obsday_id = ucomp_db_obsday_insert(run.date, db, $
                                     status=status, $
                                     logger_name=run.logger_name)
  if (status ne 0L) then goto, done

  process_state = 'crashed'

  sw_id = ucomp_db_sw_insert(db, status=status, logger_name=run.logger_name)
  hostname = mg_hostname()
  iso_format = '(C(CYI, "-", CMOI02, "-", CDI02, "T", CHI02, ":", CMI02, ":", CSI02))'
  now = string(systime(/julian), $
               format=iso_format)

  q = 'select process_id from ucomp_process where obsday_id=%d limit 1;'
  processes = db->query(q, obsday_id, status=status, count=n_processes)
  if (status ne 0L) then goto, done

  if (n_processes eq 0L) then begin
    mg_log, 'inserting a new row into ucomp_process...', name=run.logger_name, /info
    cmd = 'insert into ucomp_process (obsday_id, ucomp_sw_id, date_processed, status, hostname) values (%d, %d, ''%s'', ''%s'', ''%s'')'
    db->execute, cmd, obsday_id, sw_id, now, process_state, hostname, status=status
  endif else begin
    process_id = processes[0].process_id
    mg_log, 'updating row in ucomp_process to %s...', process_state, $
            name=run.logger_name, /info
    cmd = 'update ucomp_process set ucomp_sw_id=%d, date_processed=''%s'', status=''%s'', hostname=''%s'' where process_id=%d'
    db->execute, cmd, sw_id, now, process_state, hostname, process_id, status=status
  endelse

  done:
  if (obj_valid(db)) then obj_destroy, db
end
