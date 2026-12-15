<script setup lang="ts">
// Overrides the Docus footer, which only shows a copyright line: an open
// source library also owes its license and where to get the packages.
const { locale, localePath } = useDocusI18n()

const fr = computed(() => locale.value === 'fr')
const license = computed(() => fr.value
  ? { before: 'Publié sous licence', after: '.' }
  : { before: 'Released under the', after: ' license.' })
const links = computed(() => [
  { label: 'pub.dev', to: 'https://pub.dev/packages/qora', target: '_blank' },
  { label: 'GitHub', to: 'https://github.com/meragix/qora', target: '_blank' },
  { label: fr.value ? 'Versions' : 'Changelog', to: localePath('/changelog') },
])
</script>

<template>
  <div class="flex flex-col gap-2 text-sm text-muted sm:flex-row sm:items-center sm:gap-4">
    <span>
      {{ license.before }}
      <ULink
        to="https://github.com/meragix/qora/blob/main/LICENSE"
        target="_blank"
        class="text-default hover:text-primary"
      >MIT</ULink>{{ license.after }}
      © {{ new Date().getFullYear() }} Meragix
    </span>
    <nav
      :aria-label="fr ? 'Liens du projet' : 'Project links'"
      class="flex gap-4"
    >
      <ULink
        v-for="link in links"
        :key="link.label"
        :to="link.to"
        :target="link.target"
        class="hover:text-default"
      >
        {{ link.label }}
      </ULink>
    </nav>
  </div>
</template>
