//
//  ContentView.swift
//  dicee-swiftUI
//
//  Created by Thomas Daly on 9/15/25.
//

import SwiftUI
import AVFoundation

struct ShutTheBoxGameView: View {
    let tileCount: Int
    @State var leftDiceNumber: Int8 = 1
    @State var rightDiceNumber: Int8 = 1
    @State private var openTiles: [Int8]
    init(tileCount: Int) {
        self.tileCount = tileCount
        self._openTiles = State(initialValue: Array(1...tileCount).map { Int8($0) })
    }
    @State private var selectedTiles: Set<Int8> = []
    @State private var currentRollSum: Int8 = 0
    @State private var gameOver: Bool = false
    @State private var showRollButton = true
    @State private var message: String = ""
    
    @State private var audioPlayer: AVAudioPlayer?
    
    var remainingScore: Int8 {
        openTiles.reduce(0, +)
    }
    
    var isValidMove: Bool {
        selectedTiles.reduce(0, +) == currentRollSum && !selectedTiles.isEmpty
    }
    
    var body: some View {
        ZStack {
            Image("background")
                .resizable()
                .edgesIgnoringSafeArea(.all)
            
            VStack (spacing:20) {
                // Title
                Text("Shut the box")
                    .font(.largeTitle)
                    .fontWeight(.heavy)
                    .foregroundColor(.white)
                
                // Tiles
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 10) {
                    ForEach(1...tileCount, id: \.self) { number in
                        TileView(
                            number: Int8(number),
                            isOpen: openTiles.contains(Int8(number)),
                            isSelected: selectedTiles.contains(Int8(number)),
                        )
                        .onTapGesture {
                            tileTapped(Int8(number))
                        }
                    }
                }
                .padding(.horizontal)
                
                // dice
                HStack {
                    DiceView(n: leftDiceNumber)
                    DiceView(n: rightDiceNumber)
                }
                
                .padding()
                // roll sum
                
                if currentRollSum > 0 {
                    Text("Roll: \(currentRollSum)")
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
                
                // status
                
                if gameOver {
                    VStack {
                        Text("Game over")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundColor(.yellow)
                        
                        Text("Final Score: \(remainingScore)")
                            .font(.title2)
                            .foregroundColor(.white)
                    }
                } else if !message.isEmpty {
                    Text(message)
                        .font(.title3)
                        .foregroundColor(.orange)
                    
                }
                    
                Spacer()
                HStack(spacing: 20) {
                    if !gameOver {
                        Button("Roll dice") {
                            rollDice()
                        }
                        .buttonStyle(GameButtonStyle(color: .white))
                    }
                
                
                // buttons
                
                    if !selectedTiles.isEmpty {
                        Button("Close tiles") {
                            closeSelectedTiles()
                           
                        }
                        .buttonStyle(GameButtonStyle(color: isValidMove ? .green : .gray))
                        .disabled(!isValidMove)
                    }
                    
                    Button("New game") {
                        resetGame()
                    }
                    .buttonStyle(GameButtonStyle(color: .red))
                }
                .padding(.bottom, 30)
            }
        }
    }
    // MARK: - Game logic
    private func playWinSound() {
        guard let url = Bundle.main.url(forResource: "win", withExtension: "mp3") else {
            print("Sound file not found")
            return
        }
        do { audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.play()
        } catch {
            print("Failed to play sound: \(error.localizedDescription)")
        }
    }
    
    private func playConsSound() {
        guard let url = Bundle.main.url(forResource: "cons", withExtension: "mp3") else {
            print("Sound file not found")
            return
        }
        do { audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.play()
        } catch {
            print("Failed to play sound: \(error.localizedDescription)")
        }
    }
    
    private func rollDice() {
        guard !gameOver else { return }
        
        leftDiceNumber = Int8.random(in: 1...6)
        rightDiceNumber = Int8.random(in: 1...6)
        currentRollSum = leftDiceNumber + rightDiceNumber
        selectedTiles.removeAll()
        // Check if any valid move exists
        if !hasValidMove(for: currentRollSum) {
            message = "No possible move. Game over."
            gameOver = true
        } else {
            message = ""
        }
    }
    private func hasValidMove(for target: Int8) -> Bool {
        let tiles = Array(openTiles)
        return canMakeSum(target: target, from: tiles)
    }
    
    private func canMakeSum(target: Int8, from numbers: [Int8], index: Int8 = 0) -> Bool {
        if target == 0 { return true }
        if index == numbers.count || target < 0 { return false }
        // Try including this number
        if canMakeSum(target: target - numbers[Int(index)], from: numbers, index: index + 1) {
            return true
        }
        // Try excluding this number
        return canMakeSum(target: target, from: numbers, index: index + 1)
    }
    
    private func tileTapped(_ number: Int8) {
        guard openTiles.contains(number) else { return }
        
        if selectedTiles.contains(number) {
            selectedTiles.remove(number)
        } else {
            // simple check: don't allow selection if it would exceed roll
            if selectedTiles.reduce(0, +) + number <= currentRollSum {
                selectedTiles.insert(number)
            }
        }
    }
    
    private func closeSelectedTiles() {
        guard isValidMove else { return }
        
        openTiles.removeAll { selectedTiles.contains($0)}
        selectedTiles.removeAll()
        currentRollSum = 0
        message = ""
        
        // Check win condition
        if openTiles.isEmpty {
            message = "You've won!"
            gameOver = true
            showRollButton = false
            
            playWinSound()
            return
        }
        // new rule: If only 1 is left, game ends ===
        if openTiles == [1] {
            message = "Game over. You can't roll a 1"
            gameOver = true
            playConsSound()
        }
    }
    
    private func resetGame() {
        openTiles = Array((1...tileCount).map { Int8($0) })
        selectedTiles.removeAll()
        currentRollSum = 0
        gameOver = false
        showRollButton = true
        leftDiceNumber = 1
        rightDiceNumber = 1
        message = ""
    }
}

// MARK: - Supporting Views

struct TileView: View {
    let number: Int8
    let isOpen: Bool
    let isSelected: Bool
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(isOpen ? (isSelected ? Color.yellow : Color.white) : Color.gray.opacity(0.4))
                    .shadow(radius: isOpen ? 4 : 1)
                
                Text("\(number)")
                    .font(.system(
                        size: min(geometry.size.width * 0.35, 38)
                        , weight: .bold))
                    .minimumScaleFactor(0.55)
                    .lineLimit(1)
                    .foregroundColor(isOpen ? .black : .white.opacity(0.6))
        }
        
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 110)
        .padding(5)
    }
}
    
    
    struct GameButtonStyle: ButtonStyle {
        let color: Color
        
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .font(.title2)
                .fontWeight(.heavy)
                .foregroundColor(color == .white ? .black : .white)
                .padding(.horizontal, 30)
                .padding(.vertical, 12)
                .background(color)
                .cornerRadius(12)
                .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
        }
    }
    
    struct DiceView: View {
        let n: Int8
        
        var body: some View {
            Image("dice\(n)")
                .resizable()
                .aspectRatio(1, contentMode: .fit)
                .padding()
        }
    }
    
    #Preview {
        ShutTheBoxGameView(tileCount: 9)
        ShutTheBoxGameView(tileCount: 10)
        ShutTheBoxGameView(tileCount: 11)
        ShutTheBoxGameView(tileCount: 12)
    }
    

