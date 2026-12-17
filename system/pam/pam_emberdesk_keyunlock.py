# SPDX-License-Identifier: GPL-3.0-or-later
# pam_emberdesk_keyunlock: unlock the keyrings after a face (Howdy) login.
#
# Loaded by pam_python (Python 2.7) from /etc/pam.d/sddm, see system/pam/sddm.
#
#   session phase  after a successful PASSWORD login the verified password
#                  is sealed with the TPM (systemd-creds, host+tpm2) to
#                  /etc/emberdesk/login-secrets/<user>.cred (root only). Re-sealed
#                  automatically when the password changes.
#   auth phase     after a successful FACE login (the password check was
#                  skipped, so no PAM_AUTHTOK is set) the sealed password is
#                  unsealed and set as PAM_AUTHTOK, so pam_gnome_keyring and
#                  pam_kwallet5 unlock as if it had been typed.
#
# Fails safe: any problem (no TPM, stale secret, ...) just means the keyring
# isn't unlocked; the login itself is never affected (always PAM_IGNORE).
# The secret only opens on this machine (TPM + /var/lib/systemd host key),
# and only root can unseal it.

import os
import subprocess
import syslog

CRED_DIR = "/etc/emberdesk/login-secrets"
SYSTEMD_CREDS = "/usr/bin/systemd-creds"


def _log(msg):
    syslog.openlog("pam_emberdesk_keyunlock", 0, syslog.LOG_AUTH)
    syslog.syslog(syslog.LOG_INFO, msg)


def _usable(user):
    if not user or user == "root" or "/" in user or user.startswith("."):
        return False
    try:
        import pwd
        return pwd.getpwnam(user).pw_uid >= 1000
    except (KeyError, ImportError):
        return False


def _path(user):
    return os.path.join(CRED_DIR, user + ".cred")


def _name(user):
    return "emberdesk-login-" + user


def _unseal(user):
    path = _path(user)
    if not os.path.isfile(path):
        return None
    proc = subprocess.Popen([SYSTEMD_CREDS, "decrypt", "--name=" + _name(user), path, "-"],
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    out, _err = proc.communicate()
    if proc.returncode != 0:
        _log("could not unseal the stored password for %s" % user)
        return None
    return out


def _seal(user, secret):
    if not os.path.isdir(CRED_DIR):
        os.makedirs(CRED_DIR, 0o700)
    os.chmod(CRED_DIR, 0o700)
    tmp = _path(user) + ".tmp"
    proc = subprocess.Popen([SYSTEMD_CREDS, "encrypt", "--with-key=host+tpm2",
                             "--name=" + _name(user), "-", tmp],
                            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    proc.communicate(secret)
    if proc.returncode != 0:
        if os.path.exists(tmp):
            os.unlink(tmp)
        _log("could not seal the password for %s" % user)
        return
    os.chmod(tmp, 0o600)
    os.rename(tmp, _path(user))
    _log("sealed the login password for %s" % user)


def pam_sm_authenticate(pamh, flags, argv):
    try:
        # A password was given (password path, or a failed attempt): not ours.
        if pamh.authtok is not None:
            return pamh.PAM_IGNORE
        user = pamh.get_user(None)
        if not _usable(user):
            return pamh.PAM_IGNORE
        secret = _unseal(user)
        if secret:
            pamh.authtok = secret
            _log("face login: keyring password provided for %s" % user)
    except Exception as err:  # never break a login
        _log("auth: %s" % err)
    return pamh.PAM_IGNORE


def pam_sm_setcred(pamh, flags, argv):
    return pamh.PAM_IGNORE


def pam_sm_open_session(pamh, flags, argv):
    # Runs only after a successful login. With a typed password, PAM_AUTHTOK
    # is that (verified) password: keep the sealed copy current.
    try:
        secret = pamh.authtok
        user = pamh.user
        if not secret or not _usable(user):
            return pamh.PAM_IGNORE
        if _unseal(user) != secret:
            _seal(user, secret)
    except Exception as err:
        _log("session: %s" % err)
    return pamh.PAM_IGNORE


def pam_sm_close_session(pamh, flags, argv):
    return pamh.PAM_IGNORE
