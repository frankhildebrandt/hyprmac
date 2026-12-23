/** Write arguments as one command line. Whatever the shell would change is put in single quotes. */
export function commandLine(args: string[]) {
  return args
    .map((arg) => (/^[\w@%+=:,./-]+$/.test(arg) ? arg : `'${arg.replaceAll("'", "'\\''")}'`))
    .join(' ')
}
