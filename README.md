# UCoMP Pipeline

The UCoMP pipeline processes data from the Upgraded Coronal Multi-channel
Polarimeter (UCoMP), a coronagraph at the Mauna Loa Solar Observatory (MLSO).
It ingests level 0 FITS data from the instrument and produces:

- level 1 FITS products and quicklook image files, as well as some animations
- level 2 FITS products and quicklook image files, as well as some animations
- level 3 FITS products and quicklook image files (density)
- engineering plots to monitor instrument performance, data quality, and the
  performance of the pipeline itself
- a detailed log of the actions the pipeline performed
- optionally, updates to a database with the created files


## Usage

### Requirements

- IDL
- CMake 3.12 or later
- Python 3 (for the `ucomp` command line script)
- a config file specifying the required options, see `config/ucomp.spec.cfg`
  for more discussion of the option

Optional:

- mgunit, to run the unit tests
- IDLdoc, to build the API documentation


### Building and installing

The `linux_configure` and `mac_configure` scripts run CMake into a fresh
`build/` directory. Edit the paths in them (IDL_ROOT_DIR, Python3_ROOT_DIR,
CONFIG_DIR, install prefix) for your machine, then:

``` console
$ ./linux_configure          # or ./mac_configure
$ cd build
$ make
$ make install
```

The configure scripts accept an optional suffix that is appended to the
install prefix, which is useful for a development install alongside a
production one. For example, `./linux_configure dev` installs to
`~/software/ucomp-pipeline.dev`.


### Using the pipeline

See the repo wiki for:

- requirements for running the pipeline
- building and installation instructions
- how to run the pipeline
- guidelines for the code in the repo


### Running the pipeline

The installed `bin/ucomp` script is the interface for running and inspecting
the pipeline. Run `ucomp --help` for the full list of sub-commands, or
`ucomp SUB-COMMAND --help` for help on a single one. The main processing
sub-commands are:

    ucomp realtime    (rt)   run the realtime pipeline
    ucomp end-of-day  (eod)  run the end-of-day pipeline
    ucomp calibration (cal)  produce calibration files for the date(s)
    ucomp reprocess          reprocess date(s)

Each takes dates in the form YYYYMMDD, including comma-separated lists and
hyphenated ranges (the end date of a range is not included), and a
`-f/--flags` option selecting the config file `ucomp.FLAGS.cfg` in the config
directory (default "latest"). For example:

``` console
$ ucomp eod -f production 20240401
$ ucomp reprocess -f reprocess 20240401-20240410
```

will use `ucomp.production.cfg` and `ucomp.reprocess.cfg` in the ucomp-config
directory specified in the build process.

The options for the config file are specified in config/ucomp.spec.cfg; the
config files themselves live in the `ucomp-config` repo.


### Documentation

From the build directory, `make doc` builds the API documentation (requires
IDLdoc) into build/api-docs. The product guide in docs/ can be built to PDF
with the Makefile in that directory. Jupyter notebook tutorials on using the
WCS of UCoMP files are in tutorials/.


### Tests

Unit tests use mgunit and live in the `unit/` directory, mirroring the layout
of `src/`. They require the `ucomp-config` repo checked out next to this one,
since they read `../ucomp-config/ucomp.unit.cfg`. From the build directory:

``` console
$ make unit        # run all unit tests, output to stdout
$ make htmlunit    # run all unit tests, output to build/unittests.html
$ make regression  # run the regression tests
```

To run a subset of the unit tests, call `ucomp_run_unittests` from IDL with
the `tests` keyword, e.g.:

    IDL> ucomp_run_unittests, tests='ucomp_gbu_background_diff_ut'


## Repo structure

- The `analysis` directory contains scripts that perform various analysis of
  pipeline output.
- The `bin` directory contains executable scripts that run the pipeline and
  perform other maintenance tasks.
- The `cmake` directory contains some CMake modules for the build process.
- The `config` directory contains the specification for the config file that
  controls the options for running the pipeline.
- The `docs` directory contains some documentation.
- The `gen` directory contains routines that are generally useful for MLSO
  instrument pipelines.
- The `lib` directory contains more general library routines not written by
  MLSO.
- The `regression` directory contains code specifically for the regression
  tests.
- The `resource` directory contains non-source code files used by the pipeline:
  distortion correction coefficients, demodulation coefficients, the epochs
  file, information about the wave regions, database table specifications, color
  tables, hot pixel locations, file validation specifications, and logo images.
- The `scripts` directory contains scripts that are run to maintain the repo:
  create the documentation, run the unit tests, find SSW dependencies, etc.
- The `src` directory contains all the UCoMP-specific pipeline code.
- The `ssw` directory contains SolarSoft routines needed for the pipeline. Only
  the routines necessary for the pipeline are included and are not automatically
  updated so that the pipeline does not break if SolarSoft is updated.
- The `unit` directory contains the unit tests.


## Citation and license

If you use this software, please cite it as described in CITATION.cff.

The pipeline is distributed under the NCAR/MLSO UCoMP-Pipeline Open Source
Academic Research License Agreement; see LICENSE.