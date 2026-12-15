export default defineAppConfig({
  header: {
    title: "Qora",
    logo: {
      // light: "/logo/logo-dark.svg",
      // dark: "/logo/logo-light.svg",
      // alt: "Qora Logo",
      favicon: "/favicon.ico",
    },
  },
  ui: {
    colors: {
      primary: "purple",
      neutral: "zinc",
    },
    prose: {
      pre: {
        slots: {
          // Nuxt UI wraps long code lines, which breaks Dart indentation on
          // phones: keep lines whole and scroll the block instead.
          base: "whitespace-pre break-normal",
        },
      },
    },
  },
  socials: {
    discord: "https://discord.gg/meragix",
    x: "https://x.com/meragix",
  },
});
