///|
/// Tests for syntax tree types

// =============================================================================
// NodeType Tests
// =============================================================================

test "NodeType::new creates regular node type" {
  let nt = @syntree.NodeType::new(1, "Identifier")
  assert_eq(nt.id, 1)
  assert_eq(nt.name, "Identifier")
  assert_eq(nt.is_error, false)
}

///|
test "NodeType::error creates error node type" {
  let nt = @syntree.NodeType::error(0)
  assert_eq(nt.id, 0)
  assert_eq(nt.name, "Error")
  assert_eq(nt.is_error, true)
}

// =============================================================================
// Tree Tests
// =============================================================================

///|
test "Tree::leaf creates leaf node" {
  let nt = @syntree.NodeType::new(1, "Number")
  let tree = @syntree.Tree::leaf(nt, 0, 5)
  assert_eq(tree.from(), 0)
  assert_eq(tree.to(), 5)
  assert_eq(tree.length(), 5)
  assert_eq(tree.node_type(), Some(nt))
  assert_eq(tree.children().length(), 0)
}

///|
test "Tree::node creates node with children" {
  let num_type = @syntree.NodeType::new(1, "Number")
  let expr_type = @syntree.NodeType::new(2, "BinaryExpression")
  let left = @syntree.Tree::leaf(num_type, 0, 1)
  let right = @syntree.Tree::leaf(num_type, 4, 5)
  let tree = @syntree.Tree::node(expr_type, 0, 5, [left, right])
  assert_eq(tree.from(), 0)
  assert_eq(tree.to(), 5)
  assert_eq(tree.children().length(), 2)
}

///|
test "Tree::resolve finds deepest node at position" {
  // Build tree: BinaryExpr(Num(0-1), Num(4-5))
  let num_type = @syntree.NodeType::new(1, "Number")
  let expr_type = @syntree.NodeType::new(2, "BinaryExpression")
  let left = @syntree.Tree::leaf(num_type, 0, 1)
  let right = @syntree.Tree::leaf(num_type, 4, 5)
  let tree = @syntree.Tree::node(expr_type, 0, 5, [left, right])

  // Position 0 should resolve to left child
  let resolved = tree.resolve(0)
  assert_true(resolved is Some(_))
  assert_eq(resolved.unwrap().from(), 0)
  assert_eq(resolved.unwrap().to(), 1)

  // Position 4 should resolve to right child
  let resolved2 = tree.resolve(4)
  assert_true(resolved2 is Some(_))
  assert_eq(resolved2.unwrap().from(), 4)
  assert_eq(resolved2.unwrap().to(), 5)

  // Position 2 (between children) should resolve to parent
  let resolved3 = tree.resolve(2)
  assert_true(resolved3 is Some(_))
  assert_eq(resolved3.unwrap().from(), 0)
  assert_eq(resolved3.unwrap().to(), 5)

  // Position outside should return None
  let resolved4 = tree.resolve(10)
  assert_true(resolved4 is None)
}

// =============================================================================
// TreeCursor Tests
// =============================================================================

///|
test "TreeCursor navigates tree" {
  let num_type = @syntree.NodeType::new(1, "Number")
  let expr_type = @syntree.NodeType::new(2, "BinaryExpression")
  let left = @syntree.Tree::leaf(num_type, 0, 1)
  let right = @syntree.Tree::leaf(num_type, 4, 5)
  let tree = @syntree.Tree::node(expr_type, 0, 5, [left, right])
  let cursor = @syntree.TreeCursor::new(tree)

  // Start at root
  assert_true(cursor.at_root())
  assert_eq(cursor.depth(), 0)
  assert_eq(cursor.name(), "BinaryExpression")

  // Move to first child
  assert_true(cursor.first_child())
  assert_eq(cursor.depth(), 1)
  assert_eq(cursor.name(), "Number")
  assert_eq(cursor.from(), 0)

  // Move to sibling
  assert_true(cursor.next_sibling())
  assert_eq(cursor.name(), "Number")
  assert_eq(cursor.from(), 4)

  // No more siblings
  assert_false(cursor.next_sibling())

  // Go back to parent
  assert_true(cursor.parent())
  assert_true(cursor.at_root())
  assert_eq(cursor.name(), "BinaryExpression")

  // Can't go above root
  assert_false(cursor.parent())
}

///|
test "TreeCursor::reset returns to root" {
  let num_type = @syntree.NodeType::new(1, "Number")
  let expr_type = @syntree.NodeType::new(2, "Expr")
  let child = @syntree.Tree::leaf(num_type, 0, 1)
  let tree = @syntree.Tree::node(expr_type, 0, 1, [child])
  let cursor = @syntree.TreeCursor::new(tree)
  assert_true(cursor.first_child())
  assert_eq(cursor.depth(), 1)
  cursor.reset()
  assert_true(cursor.at_root())
  assert_eq(cursor.depth(), 0)
}

// =============================================================================
// Tree Iteration Tests
// =============================================================================

///|
test "Tree::iter visits all nodes depth-first" {
  let a_type = @syntree.NodeType::new(1, "A")
  let b_type = @syntree.NodeType::new(2, "B")
  let c_type = @syntree.NodeType::new(3, "C")

  // Tree: A(B, C)
  let b = @syntree.Tree::leaf(b_type, 0, 1)
  let c = @syntree.Tree::leaf(c_type, 1, 2)
  let a = @syntree.Tree::node(a_type, 0, 2, [b, c])
  let names : Array[String] = []
  for node in a.iter() {
    match node.node_type() {
      Some(t) => names.push(t.name)
      None => ()
    }
  }
  assert_eq(names.length(), 3)
  assert_eq(names[0], "A")
  assert_eq(names[1], "B")
  assert_eq(names[2], "C")
}

// =============================================================================
// TreeBuffer Tests
// =============================================================================

///|
test "TreeBuffer stores nodes compactly" {
  let types = [
    @syntree.NodeType::new(1, "Num"),
    @syntree.NodeType::new(2, "Op"),
  ]
  let buffer = @syntree.TreeBuffer::new(types)
  assert_eq(buffer.node_count(), 0)
  buffer.push_leaf(1, 0, 3)
  assert_eq(buffer.node_count(), 1)
  let node = buffer.get_node(0)
  assert_true(node is Some(_))
  let (type_id, from, to, size) = node.unwrap()
  assert_eq(type_id, 1)
  assert_eq(from, 0)
  assert_eq(to, 3)
  assert_eq(size, 4)
}

// =============================================================================
// Additional TreeBuffer Tests
// =============================================================================

///|
test "TreeBuffer stores multiple nodes" {
  let types = [@syntree.NodeType::new(1, "A"), @syntree.NodeType::new(2, "B")]
  let buffer = @syntree.TreeBuffer::new(types)
  buffer.push_leaf(1, 0, 5)
  buffer.push_leaf(2, 5, 10)
  buffer.push_leaf(1, 10, 15)
  assert_eq(buffer.node_count(), 3)
  let node0 = buffer.get_node(0).unwrap()
  assert_eq(node0.0, 1) // type_id
  assert_eq(node0.1, 0) // from
  assert_eq(node0.2, 5) // to
  let node1 = buffer.get_node(1).unwrap()
  assert_eq(node1.0, 2)
  assert_eq(node1.1, 5)
  assert_eq(node1.2, 10)
  let node2 = buffer.get_node(2).unwrap()
  assert_eq(node2.0, 1)
  assert_eq(node2.1, 10)
  assert_eq(node2.2, 15)
}

///|
test "TreeBuffer::get_node returns None for invalid index" {
  let types = [@syntree.NodeType::new(1, "A")]
  let buffer = @syntree.TreeBuffer::new(types)
  buffer.push_leaf(1, 0, 5)
  assert_true(buffer.get_node(0) is Some(_))
  assert_true(buffer.get_node(1) is None)
  assert_true(buffer.get_node(100) is None)
}

// =============================================================================
// Additional Tree Tests
// =============================================================================

///|
test "Tree::length returns correct length" {
  let nt = @syntree.NodeType::new(1, "Test")
  let tree = @syntree.Tree::leaf(nt, 10, 25)
  assert_eq(tree.length(), 15)
}

///|
test "Tree::node with empty children" {
  let nt = @syntree.NodeType::new(1, "Empty")
  let tree = @syntree.Tree::node(nt, 0, 10, [])
  assert_eq(tree.children().length(), 0)
  assert_eq(tree.from(), 0)
  assert_eq(tree.to(), 10)
}

///|
test "Tree::node_type returns None for Buffered" {
  let types = [@syntree.NodeType::new(1, "A")]
  let buffer = @syntree.TreeBuffer::new(types)
  buffer.push_leaf(1, 0, 5)
  let tree = @syntree.Tree::Buffered(buffer~, from=0, to=5)
  assert_true(tree.node_type() is None)
}

///|
test "Tree::children returns empty for Buffered" {
  let types = [@syntree.NodeType::new(1, "A")]
  let buffer = @syntree.TreeBuffer::new(types)
  buffer.push_leaf(1, 0, 5)
  let tree = @syntree.Tree::Buffered(buffer~, from=0, to=5)
  assert_eq(tree.children().length(), 0)
}

// =============================================================================
// Additional TreeCursor Tests
// =============================================================================

///|
test "TreeCursor on leaf node" {
  let nt = @syntree.NodeType::new(1, "Leaf")
  let tree = @syntree.Tree::leaf(nt, 0, 5)
  let cursor = @syntree.TreeCursor::new(tree)
  assert_eq(cursor.name(), "Leaf")
  assert_false(cursor.first_child())
  assert_false(cursor.next_sibling())
  assert_false(cursor.parent())
}

///|
test "TreeCursor handles single-level tree" {
  let root_type = @syntree.NodeType::new(1, "Root")
  let child_type = @syntree.NodeType::new(2, "Child")
  let c1 = @syntree.Tree::leaf(child_type, 0, 1)
  let c2 = @syntree.Tree::leaf(child_type, 1, 2)
  let c3 = @syntree.Tree::leaf(child_type, 2, 3)
  let root = @syntree.Tree::node(root_type, 0, 3, [c1, c2, c3])
  let cursor = @syntree.TreeCursor::new(root)

  // Go to first child
  assert_true(cursor.first_child())
  assert_eq(cursor.from(), 0)

  // Go through siblings
  assert_true(cursor.next_sibling())
  assert_eq(cursor.from(), 1)
  assert_true(cursor.next_sibling())
  assert_eq(cursor.from(), 2)

  // No more siblings
  assert_false(cursor.next_sibling())

  // Back to parent
  assert_true(cursor.parent())
  assert_eq(cursor.name(), "Root")
}

// =============================================================================
// Tree::resolve Edge Cases
// =============================================================================

///|
test "Tree::resolve at boundary positions" {
  let num_type = @syntree.NodeType::new(1, "Number")
  let expr_type = @syntree.NodeType::new(2, "Expr")

  // Tree: Expr(0-10) contains Number(2-5)
  let num = @syntree.Tree::leaf(num_type, 2, 5)
  let expr = @syntree.Tree::node(expr_type, 0, 10, [num])

  // Position 0 - at start of expr but before num
  let r0 = expr.resolve(0)
  assert_true(r0 is Some(_))
  assert_eq(r0.unwrap().node_type().unwrap().name, "Expr")

  // Position 2 - at start of num
  let r2 = expr.resolve(2)
  assert_true(r2 is Some(_))
  assert_eq(r2.unwrap().node_type().unwrap().name, "Number")

  // Position 5 - at end of num
  let r5 = expr.resolve(5)
  assert_true(r5 is Some(_))
  assert_eq(r5.unwrap().node_type().unwrap().name, "Number")

  // Position 6 - after num but still in expr
  let r6 = expr.resolve(6)
  assert_true(r6 is Some(_))
  assert_eq(r6.unwrap().node_type().unwrap().name, "Expr")

  // Position 10 - at end of expr (inclusive)
  let r10 = expr.resolve(10)
  assert_true(r10 is Some(_))
  assert_eq(r10.unwrap().node_type().unwrap().name, "Expr")

  // Position 11 - outside tree
  let r11 = expr.resolve(11)
  assert_true(r11 is None)
}

///|
test "Tree::resolve with multiple children" {
  let num_type = @syntree.NodeType::new(1, "Num")
  let op_type = @syntree.NodeType::new(2, "Op")
  let expr_type = @syntree.NodeType::new(3, "BinExpr")

  // BinExpr(0-9): Num(0-2), Op(3-4), Num(5-8)
  // Using non-overlapping ranges to avoid boundary ambiguity
  let left = @syntree.Tree::leaf(num_type, 0, 2)
  let op = @syntree.Tree::leaf(op_type, 3, 4)
  let right = @syntree.Tree::leaf(num_type, 5, 8)
  let expr = @syntree.Tree::node(expr_type, 0, 9, [left, op, right])

  // Position in left
  let r1 = expr.resolve(1)
  assert_eq(r1.unwrap().node_type().unwrap().name, "Num")
  assert_eq(r1.unwrap().from(), 0)

  // Position in op
  let r3 = expr.resolve(3)
  assert_eq(r3.unwrap().node_type().unwrap().name, "Op")

  // Position in gap (between left and op) - resolves to parent
  let r_gap = expr.resolve(2)
  // Position 2 is at boundary of left(0-2), so it's still in left
  assert_eq(r_gap.unwrap().node_type().unwrap().name, "Num")

  // Position in right
  let r6 = expr.resolve(6)
  assert_eq(r6.unwrap().node_type().unwrap().name, "Num")
  assert_eq(r6.unwrap().from(), 5)
}

// =============================================================================
// Tree Iteration Edge Cases
// =============================================================================

///|
test "Tree::iter on empty tree" {
  let nt = @syntree.NodeType::new(1, "Empty")
  let tree = @syntree.Tree::node(nt, 0, 0, [])
  let count = tree.iter().count()
  assert_eq(count, 1) // Just the root
}

///|
test "Tree::iter visits in correct order" {
  // Build a specific tree structure
  let a = @syntree.NodeType::new(1, "A")
  let b = @syntree.NodeType::new(2, "B")
  let c = @syntree.NodeType::new(3, "C")
  let d = @syntree.NodeType::new(4, "D")

  // Structure: A(B(D), C)
  let d_node = @syntree.Tree::leaf(d, 0, 1)
  let b_node = @syntree.Tree::node(b, 0, 2, [d_node])
  let c_node = @syntree.Tree::leaf(c, 2, 3)
  let a_node = @syntree.Tree::node(a, 0, 3, [b_node, c_node])
  let names : Array[String] = []
  for node in a_node.iter() {
    match node.node_type() {
      Some(t) => names.push(t.name)
      None => ()
    }
  }

  // Depth-first: A, B, D, C
  assert_eq(names.length(), 4)
  assert_eq(names[0], "A")
  assert_eq(names[1], "B")
  assert_eq(names[2], "D")
  assert_eq(names[3], "C")
}

// =============================================================================
// LineCache Tests
// =============================================================================

///|
/// Simple mock highlighter for testing
fn mock_highlight(source : String) -> Array[@syntree.HighlightToken] {
  let tokens : Array[@syntree.HighlightToken] = []
  let chars = source.to_array()
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if c >= 'a' && c <= 'z' {
      let start = i
      while i < chars.length() && chars[i] >= 'a' && chars[i] <= 'z' {
        i += 1
      }
      tokens.push(
        @syntree.HighlightToken::new(start, i, @syntree.HighlightTag::Keyword),
      )
    } else if c >= '0' && c <= '9' {
      let start = i
      while i < chars.length() && chars[i] >= '0' && chars[i] <= '9' {
        i += 1
      }
      tokens.push(
        @syntree.HighlightToken::new(start, i, @syntree.HighlightTag::Number),
      )
    } else {
      i += 1
    }
  }
  tokens
}

///|
test "LineCache::new creates cache from source" {
  let source = "foo bar\nbaz 123"
  let cache = @syntree.LineCache::new(source, mock_highlight)
  assert_eq(cache.line_count(), 2)
  assert_eq(cache.get_source(), source)
}

///|
test "LineCache distributes tokens to lines" {
  let source = "abc\n123\nxyz"
  let cache = @syntree.LineCache::new(source, mock_highlight)
  assert_eq(cache.line_count(), 3)

  // Line 0: "abc" -> one keyword token
  let line0 = cache.get_line_tokens(0)
  assert_eq(line0.length(), 1)
  assert_eq(line0[0].tag, @syntree.HighlightTag::Keyword)

  // Line 1: "123" -> one number token
  let line1 = cache.get_line_tokens(1)
  assert_eq(line1.length(), 1)
  assert_eq(line1[0].tag, @syntree.HighlightTag::Number)

  // Line 2: "xyz" -> one keyword token
  let line2 = cache.get_line_tokens(2)
  assert_eq(line2.length(), 1)
  assert_eq(line2[0].tag, @syntree.HighlightTag::Keyword)
}

///|
test "LineCache::all_tokens returns flattened tokens" {
  let source = "abc 123"
  let cache = @syntree.LineCache::new(source, mock_highlight)
  let all = cache.all_tokens()
  assert_eq(all.length(), 2)
}

///|
test "LineCache::get_line_tokens returns empty for invalid line" {
  let source = "test"
  let cache = @syntree.LineCache::new(source, mock_highlight)
  assert_eq(cache.get_line_tokens(-1).length(), 0)
  assert_eq(cache.get_line_tokens(100).length(), 0)
}

///|
test "LineCache handles empty source" {
  let source = ""
  let cache = @syntree.LineCache::new(source, mock_highlight)
  assert_eq(cache.line_count(), 1)
  assert_eq(cache.get_line_tokens(0).length(), 0)
}

///|
test "LineCache handles single line" {
  let source = "hello world"
  let cache = @syntree.LineCache::new(source, mock_highlight)
  assert_eq(cache.line_count(), 1)
  let tokens = cache.get_line_tokens(0)
  assert_eq(tokens.length(), 2) // "hello" and "world"
}

///|
test "LineCache::update re-tokenizes from edit line" {
  let source = "aaa\nbbb\nccc"
  let cache = @syntree.LineCache::new(source, mock_highlight)
  assert_eq(cache.line_count(), 3)

  // Update middle line
  let new_source = "aaa\n123\nccc"
  let (start, _end) = cache.update(new_source, 1, mock_highlight)
  assert_eq(start, 0) // start_line is edit_line - 1 clamped to 0

  // Line 1 should now have number token
  let line1 = cache.get_line_tokens(1)
  assert_eq(line1.length(), 1)
  assert_eq(line1[0].tag, @syntree.HighlightTag::Number)
}

///|
test "LineCache::rebuild replaces entire cache" {
  let source = "old"
  let cache = @syntree.LineCache::new(source, mock_highlight)
  assert_eq(cache.line_count(), 1)
  cache.rebuild("new\ndata", mock_highlight)
  assert_eq(cache.line_count(), 2)
  assert_eq(cache.get_source(), "new\ndata")
}

///|
test "LineCache handles consecutive empty lines" {
  let source = "a\n\n\nb"
  let cache = @syntree.LineCache::new(source, mock_highlight)
  assert_eq(cache.line_count(), 4)
  assert_eq(cache.get_line_tokens(0).length(), 1) // "a"
  assert_eq(cache.get_line_tokens(1).length(), 0) // empty
  assert_eq(cache.get_line_tokens(2).length(), 0) // empty
  assert_eq(cache.get_line_tokens(3).length(), 1) // "b"
}
