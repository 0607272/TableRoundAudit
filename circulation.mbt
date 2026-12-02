///|
priv struct BoundedEdge {
  from : Int
  to : Int
  bounds : Bounds
}

///|
priv struct Circulation {
  residual : FixedArray[FixedArray[Int64]]
  balance : FixedArray[Int64]
  edges : Array[BoundedEdge]
  super_source : Int
  super_sink : Int
}

///|
fn Circulation::new(vertices : Int) -> Circulation {
  let size = vertices + 2
  let residual = FixedArray::makei(size, _ => FixedArray::make(size, 0L))
  {
    residual,
    balance: FixedArray::make(vertices, 0L),
    edges: [],
    super_source: vertices,
    super_sink: vertices + 1,
  }
}

///|
fn Circulation::add(
  self : Circulation,
  from : Int,
  to : Int,
  bounds : Bounds,
) -> Unit {
  self.residual[from][to] = bounds.upper - bounds.lower
  self.balance[from] -= bounds.lower
  self.balance[to] += bounds.lower
  self.edges.push({ from, to, bounds, })
}

///|
fn Circulation::search(self : Circulation) -> FixedArray[Int] {
  let parent = FixedArray::make(self.residual.length(), -1)
  let source = self.super_source
  parent[source] = source
  let queue = [source]
  let mut head = 0
  while head < queue.length() {
    let from = queue[head]
    for to in 0..<parent.length() {
      if parent[to] == -1 && self.residual[from][to] > 0L {
        parent[to] = from
        if to == self.super_sink {
          return parent
        }
        queue.push(to)
      }
    }
    head += 1
  }
  parent
}

///|
fn Circulation::solve(self : Circulation) -> FixedArray[Int]? {
  let source = self.super_source
  let sink = self.super_sink
  let mut remaining = 0L
  for vertex in 0..<source {
    let balance = self.balance[vertex]
    if balance > 0L {
      self.residual[source][vertex] = balance
      remaining += balance
    } else if balance < 0L {
      self.residual[vertex][sink] = -balance
    }
  }
  while remaining > 0L {
    let parent = self.search()
    if parent[sink] == -1 {
      return Some(parent)
    }
    let mut amount = remaining
    let mut vertex = sink
    while vertex != source {
      let capacity = self.residual[parent[vertex]][vertex]
      if capacity < amount {
        amount = capacity
      }
      vertex = parent[vertex]
    }
    vertex = sink
    while vertex != source {
      let predecessor = parent[vertex]
      self.residual[predecessor][vertex] -= amount
      self.residual[vertex][predecessor] += amount
      vertex = predecessor
    }
    remaining -= amount
  }
  None
}

///|
fn Circulation::cut_bounds(
  self : Circulation,
  reachable : FixedArray[Int],
) -> (Int64, Int64) {
  let mut required_inflow = 0L
  let mut available_outflow = 0L
  for edge in self.edges {
    let from_inside = reachable[edge.from] != -1
    let to_inside = reachable[edge.to] != -1
    if from_inside && !to_inside {
      available_outflow += edge.bounds.upper
    } else if !from_inside && to_inside {
      required_inflow += edge.bounds.lower
    }
  }
  (required_inflow, available_outflow)
}
