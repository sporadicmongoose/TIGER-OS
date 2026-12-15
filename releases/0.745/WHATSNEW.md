# What's new in TIGER 0.745 (14 December)

- **Errors are explained.** A failed disk or file action now shows a message in plain words, then what it concerns, then the error's number and name. For example: "The drive does not answer, or there is no disk in it. FD1: Error 13 (DEV_NOT_FOUND)". The deskTop uses it when a program cannot be loaded.
- If TIGER cannot load its message text (memory full, or a recovery disk), it shows the number alone.
- **Two new calls for programmers,** ErrorBox and ErrorText, show an error or return its message as a line of text. Every error code and message is listed in the manual's Appendix B.

This page is licensed under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/).
