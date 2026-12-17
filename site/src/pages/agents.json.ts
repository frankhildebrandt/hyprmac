import guide from '../agents.json'

export function GET() {
  return Response.json(guide)
}
