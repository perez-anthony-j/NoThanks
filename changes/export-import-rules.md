bump: minor

- **Export** and **Import** carry your rules as well as your blacklist, in one string.
  Imported rules go to the end of your list and start in Test. Strings from earlier
  versions still import, blacklist only.
- **Import** now shows a review before it changes anything. You tick the parts you want,
  the blacklist and each rule, then press **Import**.
- A rule you already have is not added again. If only its exempt items differ, you can
  choose to replace yours with the ones in the string. That rule then goes back to Test
  on the character doing the import.
