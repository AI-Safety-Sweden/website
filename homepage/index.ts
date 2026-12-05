type ElmPagesInit = {
  load: (elmLoaded: Promise<unknown>) => Promise<void>;
  flags: unknown;
};

const config: ElmPagesInit = {
  load: async function (elmLoaded) {
    await elmLoaded;
  },
  flags: function () {
    // Headless browsers driven by scripts set this. The signup form doesn't report progress for them.
    return { isAutomated: navigator.webdriver === true };
  },
};

export default config;
