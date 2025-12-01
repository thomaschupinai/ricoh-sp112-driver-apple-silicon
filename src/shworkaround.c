/*

				Gurich
	**	Ricoh SP110 series driver **

	Copyright (C) 2016, 2017 Gustaf Haglund <kontakt@ghaglund.se>

	This program is free software: you can redistribute it and/or modify
	it under the terms of the GNU General Public License as published by
	the Free Software Foundation, either version 3 of the License, or
	(at your option) any later version.

	This program is distributed in the hope that it will be useful,
	but WITHOUT ANY WARRANTY; without even the implied warranty of
	MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
	GNU General Public License for more details.

	You should have received a copy of the GNU General Public License
	along with this program.  If not, see <http://www.gnu.org/licenses/>.

*/

#include <gurich.h>

void gurich_workaround_pbmgen(
	struct gurich_usb * g, const char * res,
	const char * papertype, const char * psfile)
{
	char gs_cmd[512];
	char papertype_lower[64];

	if (strcmp(res, "1200") == 0) {
		res = "1200x600";
	}

	/* Copy papertype to a local buffer before modifying (avoid SIGBUS on ARM64
	   when papertype is a string literal in read-only memory) */
	strncpy(papertype_lower, papertype, sizeof(papertype_lower) - 1);
	papertype_lower[sizeof(papertype_lower) - 1] = '\0';

	for (size_t i = 0; papertype_lower[i] != '\0'; i++){
		papertype_lower[i] = tolower(papertype_lower[i]);
	}

	/* Try multiple gs locations for compatibility with CUPS sandbox */
	const char *gs_paths[] = {
		"/usr/libexec/cups/filter/gs",  /* CUPS sandbox-accessible location */
		"/usr/local/bin/gs",
		"/opt/homebrew/bin/gs",
		"/usr/bin/gs",
		"gs"  /* fallback to PATH */
	};
	const char *gs_path = gs_paths[4];  /* default to "gs" */

	for (int i = 0; i < 4; i++) {
		if (access(gs_paths[i], X_OK) == 0) {
			gs_path = gs_paths[i];
			break;
		}
	}

	snprintf(
		gs_cmd,
		sizeof(gs_cmd),
		"%s -I/usr/libexec/cups/share/ghostscript/Resource/Init "
		"-I/usr/libexec/cups/share/ghostscript/lib "
		"-dNOSAFER -sDEVICE=pbmraw -sOutputFile=%s%%03d-page.pbm "
		"-r%s -dBATCH -dNOPAUSE -sPAPERSIZE=%s %s 2>&1",
		gs_path,
		GURICH_TEMP_DIR,
		res,
		papertype_lower,
		psfile
	);

	#ifdef _DEBUG
	fprintf(stderr, "DEBUG: gs_cmd %s\n", gs_cmd);
	#endif

	/* Use popen to capture gs errors */
	FILE *gs_pipe = popen(gs_cmd, "r");
	if (gs_pipe) {
		char gs_output[256];
		while (fgets(gs_output, sizeof(gs_output), gs_pipe) != NULL) {
			/* Only show errors, not the copyright notice */
			if (strstr(gs_output, "Error") || strstr(gs_output, "error")) {
				fprintf(stderr, "ERROR: gs: %s", gs_output);
			}
		}
		int gs_ret = pclose(gs_pipe);
		if (gs_ret != 0) {
			fprintf(stderr, "ERROR: Ghostscript conversion failed (exit code %d)\n", gs_ret);
		}
	} else {
		fprintf(stderr, "ERROR: Failed to run Ghostscript\n");
	}
}
