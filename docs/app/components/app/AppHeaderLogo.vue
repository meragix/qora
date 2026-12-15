<script setup lang="ts">
// Docus shows either the logo image or the title: the mark alone does not
// name the library, so the header shows both. The mark is as tall as the
// title's font size (about 1.4x its cap height): a ring reads as large as
// the letters only with that overshoot, and any bigger it outweighs the
// name. The landing OG image renders it too, on a dark background, with
// `white`.
defineProps<{ white?: boolean }>()
const appConfig = useAppConfig()
</script>

<template>
  <span class="flex items-center gap-2">
    <img
      src="/logo/qora-mark.png"
      alt=""
      width="20"
      height="20"
      class="size-5 shrink-0"
    >
    <span :class="white ? 'text-white' : undefined">
      {{ appConfig.header?.title || 'Qora' }}
    </span>
  </span>
</template>
