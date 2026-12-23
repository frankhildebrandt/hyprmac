/** What Axo does after a long time without work. It strolls about, thinks, sits down and greets when it is back. */
export const pastime = {
  ways: [
    [{}, { act: 'think' }, { act: 'sit' }],
    [{ act: 'shrug' }, { act: 'sit' }, {}],
    [{}, { act: 'sit' }, { act: 'nod' }, {}],
  ],
  greetings: ['wave', 'welcome', 'cheer'],
}
