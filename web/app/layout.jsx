import './style.css'

export const metadata = {
  title: 'Dune Escrow · Interactive demo',
  description: 'Explore a freelance ERC-20 escrow with local Foundry scenarios.',
}

export default function Layout({ children }) {
  return <html lang="en"><body>{children}</body></html>
}
